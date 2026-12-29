# ==============================================================================
# File       : common.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Database settings and text embedding, shared by the agent and
#              the database setup so both always use the same ones.
# Tech Stack : Python 3.10, psycopg 3, pgvector, boto3, Amazon Bedrock (Titan v2)
# Needs      : PostgreSQL with pgvector; AWS credentials allowed to call Bedrock
# Run        : imported by the other files in this folder
# ==============================================================================
import getpass
import json
import os

import boto3
import numpy as np
import psycopg

AWS_REGION = os.getenv("AWS_REGION", "us-east-1")
EMBED_MODEL = os.getenv("EMBED_MODEL", "amazon.titan-embed-text-v2:0")
VECTOR_SIZE = 1024

DB_NAME = os.getenv("DB_NAME", "refunds")
DB_USER = os.getenv("DB_USER", "refund_admin")
DB_SETTINGS = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": os.getenv("DB_PORT", "5432"),
    "dbname": DB_NAME,
    "user": DB_USER,
    # the shop is in India, so "15 days" is counted in Indian days
    "options": "-c timezone=Asia/Kolkata",
}

bedrock = boto3.client("bedrock-runtime", region_name=AWS_REGION)


def db_password():
    # in AWS the container gets it from Secrets Manager, on a laptop we ask
    return os.getenv("DB_PASSWORD") or getpass.getpass(f"Password for {DB_USER}@{DB_SETTINGS['host']}: ")


def connect(password, **extra):
    # open one connection to the refunds database
    return psycopg.connect(**DB_SETTINGS, password=password, **extra)


def embed(text):
    # one text in, one unit-length Titan vector out
    body = json.dumps({"inputText": text, "dimensions": VECTOR_SIZE, "normalize": True})
    resp = bedrock.invoke_model(modelId=EMBED_MODEL, body=body)
    return np.array(json.loads(resp["body"].read())["embedding"], dtype=np.float32)
