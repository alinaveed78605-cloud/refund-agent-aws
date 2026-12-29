# ==============================================================================
# File       : modules/ecs/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Runs the web pages and the agent on Fargate, and prepares the
#              database before the agent starts.
# Tech Stack : Terraform, Amazon ECS on Fargate, CloudWatch Logs, IAM
# ==============================================================================

resource "aws_ecs_cluster" "this" {
  name = var.name
}

# lets the web pages find the agent by name instead of by address
resource "aws_service_discovery_http_namespace" "this" {
  name        = var.name
  description = "Names for containers that talk to each other"
}

resource "aws_cloudwatch_log_group" "ui" {
  name              = "/${var.name}/ui"
  retention_in_days = var.log_days
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/${var.name}/api"
  retention_in_days = var.log_days
}

locals {
  trust_ecs_tasks = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })

  titan_arn = "arn:aws:bedrock:*::foundation-model/amazon.titan-embed-text-v2:0"
  nova_arns = [
    "arn:aws:bedrock:*::foundation-model/${trimprefix(var.chat_model, "us.")}",
    "arn:aws:bedrock:${var.region}:${var.account_id}:inference-profile/${var.chat_model}",
  ]

  # the agent and the loader use the same database, but not the same login
  db_environment = [
    { name = "AWS_REGION", value = var.region },
    { name = "DB_HOST", value = var.db_address },
    { name = "DB_PORT", value = tostring(var.db_port) },
    { name = "DB_NAME", value = var.db_name },
  ]
}

# ------------------------------------------------------------------------------
# permissions
# ------------------------------------------------------------------------------

# used by ECS itself: pull images, write logs, hand the passwords to containers
resource "aws_iam_role" "execution" {
  name               = "${var.name}-execution-role"
  assume_role_policy = local.trust_ecs_tasks
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "read_secrets" {
  name = "read-passwords"
  role = aws_iam_role.execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = [var.db_admin_secret_arn, var.db_app_secret_arn, var.owner_secret_arn]
    }]
  })
}

# used by the agent code: two models, the photo bucket and the owner's mail
resource "aws_iam_role" "agent" {
  name               = "${var.name}-agent-task-role"
  assume_role_policy = local.trust_ecs_tasks
}

resource "aws_iam_role_policy" "agent" {
  name = "models-photos-and-mail"
  role = aws_iam_role.agent.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "bedrock:InvokeModel"
        Resource = concat([local.titan_arn], local.nova_arns)
      },
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = "arn:aws:s3:::${var.photo_bucket}/*"
      },
      {
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = var.topic_arn
      },
    ]
  })
}

# used by the loader code: the embedding model and one policy file
resource "aws_iam_role" "loader" {
  name               = "${var.name}-loader-task-role"
  assume_role_policy = local.trust_ecs_tasks
}

resource "aws_iam_role_policy" "loader" {
  name = "embeddings-and-policy-file"
  role = aws_iam_role.loader.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "bedrock:InvokeModel"
        Resource = local.titan_arn
      },
      {
        Effect   = "Allow"
        Action   = "s3:GetObject"
        Resource = "arn:aws:s3:::${var.policy_bucket}/${var.policy_key}"
      },
    ]
  })
}

# ------------------------------------------------------------------------------
# containers
# ------------------------------------------------------------------------------

resource "aws_ecs_task_definition" "api" {
  family                   = "${var.name}-api"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 1024
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.agent.arn

  container_definitions = jsonencode([{
    name      = "api"
    image     = var.api_image
    essential = true

    environment = concat(local.db_environment, [
      { name = "DB_USER", value = var.db_app_user },
      { name = "CHAT_MODEL", value = var.chat_model },
      { name = "PHOTO_BUCKET", value = var.photo_bucket },
      { name = "TOPIC_ARN", value = var.topic_arn },
      { name = "SITE_URL", value = var.site_url },
    ])

    secrets = [
      { name = "DB_PASSWORD", valueFrom = var.db_app_secret_arn },
      { name = "OWNER_PASSWORD", valueFrom = var.owner_secret_arn },
    ]

    portMappings = [{
      name          = "api"
      containerPort = 8000
      protocol      = "tcp"
      appProtocol   = "http"
    }]

    healthCheck = {
      command     = ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://localhost:8000/live')"]
      interval    = 15
      timeout     = 5
      retries     = 3
      startPeriod = 60
    }

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.api.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "api"
      }
    }
  }])
}

# same image as the agent, other command; it is the only one with the admin login
resource "aws_ecs_task_definition" "loader" {
  family                   = "${var.name}-loader"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 1024
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.loader.arn

  container_definitions = jsonencode([{
    name      = "loader"
    image     = var.api_image
    essential = true
    command   = ["python", "setup_database.py"]

    environment = concat(local.db_environment, [
      { name = "DB_USER", value = var.db_admin_user },
      { name = "APP_DB_USER", value = var.db_app_user },
      { name = "POLICY_SOURCE", value = "s3://${var.policy_bucket}/${var.policy_key}" },
    ])

    secrets = [
      { name = "DB_PASSWORD", valueFrom = "${var.db_admin_secret_arn}:password::" },
      { name = "APP_DB_PASSWORD", valueFrom = var.db_app_secret_arn },
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.api.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "loader"
      }
    }
  }])
}

resource "aws_ecs_task_definition" "ui" {
  family                   = "${var.name}-ui"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 1024
  execution_role_arn       = aws_iam_role.execution.arn

  container_definitions = jsonencode([{
    name        = "ui"
    image       = var.ui_image
    essential   = true
    environment = [{ name = "API_URL", value = "http://agent-api:8000" }]

    portMappings = [{
      name          = "ui"
      containerPort = 8501
      protocol      = "tcp"
      appProtocol   = "http"
    }]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ui.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "ui"
      }
    }
  }])
}

# prepare the database; runs again when the policy, a password or the image changes
resource "terraform_data" "prepare_database" {
  triggers_replace = [
    var.policy_version,
    var.db_app_secret_version,
    aws_ecs_task_definition.loader.arn,
  ]

  provisioner "local-exec" {
    command = "python3 ${path.module}/run_loader.py"

    environment = {
      LOADER_REGION          = var.region
      LOADER_CLUSTER         = aws_ecs_cluster.this.name
      LOADER_TASK_DEFINITION = aws_ecs_task_definition.loader.arn
      LOADER_SUBNETS         = join(",", var.private_subnet_ids)
      LOADER_SECURITY_GROUP  = var.api_security_group_id
      LOADER_LOG_GROUP       = aws_cloudwatch_log_group.api.name
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.execution,
    aws_iam_role_policy.read_secrets,
    aws_iam_role_policy.loader,
  ]
}

resource "aws_ecs_service" "api" {
  name                  = "agent-api"
  cluster               = aws_ecs_cluster.this.id
  task_definition       = aws_ecs_task_definition.api.arn
  desired_count         = var.copies
  launch_type           = "FARGATE"
  wait_for_steady_state = true

  network_configuration {
    subnets         = var.private_subnet_ids
    security_groups = [var.api_security_group_id]
  }

  # a release that never becomes healthy is rolled back
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  service_connect_configuration {
    enabled   = true
    namespace = aws_service_discovery_http_namespace.this.arn

    service {
      port_name      = "api"
      discovery_name = "agent-api"

      client_alias {
        dns_name = "agent-api"
        port     = 8000
      }

      # the model can take longer than the default 15 seconds
      timeout {
        idle_timeout_seconds        = 300
        per_request_timeout_seconds = 90
      }
    }
  }

  depends_on = [terraform_data.prepare_database, aws_iam_role_policy.agent]
}

resource "aws_ecs_service" "ui" {
  name                              = "agent-ui"
  cluster                           = aws_ecs_cluster.this.id
  task_definition                   = aws_ecs_task_definition.ui.arn
  desired_count                     = var.copies
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60
  wait_for_steady_state             = true

  network_configuration {
    subnets         = var.private_subnet_ids
    security_groups = [var.ui_security_group_id]
  }

  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = "ui"
    container_port   = 8501
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # client only: it calls agent-api by name
  service_connect_configuration {
    enabled   = true
    namespace = aws_service_discovery_http_namespace.this.arn
  }

  depends_on = [aws_ecs_service.api, aws_iam_role_policy_attachment.execution]
}
