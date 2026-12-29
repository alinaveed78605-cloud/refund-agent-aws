# ==============================================================================
# File       : modules/security/main.tf
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : One firewall per layer. Each layer accepts traffic only from the
#              layer in front of it: load balancer, web pages, API, database.
# Tech Stack : Terraform, AWS security groups
# ==============================================================================

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "Load balancer, the only public entry"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-alb-sg" }
}

resource "aws_security_group" "ui" {
  name        = "${var.name}-ui-sg"
  description = "Web page containers"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-ui-sg" }
}

resource "aws_security_group" "api" {
  name        = "${var.name}-api-sg"
  description = "API containers and the policy loader"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-api-sg" }
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db-sg"
  description = "PostgreSQL database"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-db-sg" }
}

# visitors reach the load balancer on http and https
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each          = toset(var.allowed_cidrs)
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from visitors"
  cidr_ipv4         = each.value
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  for_each          = toset(var.allowed_cidrs)
  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from visitors"
  cidr_ipv4         = each.value
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# the load balancer may only talk to the web pages
resource "aws_vpc_security_group_egress_rule" "alb_to_ui" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To the web pages"
  referenced_security_group_id = aws_security_group.ui.id
  from_port                    = 8501
  to_port                      = 8501
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "ui_from_alb" {
  security_group_id            = aws_security_group.ui.id
  description                  = "From the load balancer"
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8501
  to_port                      = 8501
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "api_from_ui" {
  security_group_id            = aws_security_group.api.id
  description                  = "From the web pages"
  referenced_security_group_id = aws_security_group.ui.id
  from_port                    = 8000
  to_port                      = 8000
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "db_from_api" {
  security_group_id            = aws_security_group.db.id
  description                  = "From the API and the loader"
  referenced_security_group_id = aws_security_group.api.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

# containers may call out: pull images, write logs, reach Bedrock
resource "aws_vpc_security_group_egress_rule" "ui_out" {
  security_group_id = aws_security_group.ui.id
  description       = "Outbound to anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "api_out" {
  security_group_id = aws_security_group.api.id
  description       = "Outbound to anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
