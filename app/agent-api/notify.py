# ==============================================================================
# File       : notify.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Keep the customer's photo in a private bucket and email the shop
#              owner when a refund is waiting for an answer.
# Tech Stack : Python 3.10, boto3, Amazon S3, Amazon SNS
# Needs      : PHOTO_BUCKET, TOPIC_ARN and SITE_URL set in the container
# Run        : imported by graph.py and agent_api.py
# ==============================================================================
import os
import uuid

import boto3

from common import AWS_REGION
from rules import rupees

PHOTO_BUCKET = os.getenv("PHOTO_BUCKET", "")
TOPIC_ARN = os.getenv("TOPIC_ARN", "")
SITE_URL = os.getenv("SITE_URL", "")

s3 = boto3.client("s3", region_name=AWS_REGION)
sns = boto3.client("sns", region_name=AWS_REGION)


def photo_type(data):
    # look at the first bytes, a file name can lie
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    return None


def save_photo(thread_id, data):
    # store the photo under the request id and return where it is
    kind = photo_type(data)
    key = f"{thread_id}/{uuid.uuid4().hex}.{kind.split('/')[1]}"
    s3.put_object(Bucket=PHOTO_BUCKET, Key=key, Body=data, ContentType=kind)
    return key


def read_photo(key):
    # the photo and its type, for the owner's page
    obj = s3.get_object(Bucket=PHOTO_BUCKET, Key=key)
    return obj["Body"].read(), obj["ContentType"]


def email_owner(order):
    # a lost email must not stop the refund, the request is on the owner's page anyway
    try:
        sns.publish(
            TopicArn=TOPIC_ARN,
            Subject=f"Refund waiting: order {order['order_id']}",
            Message=(f"{order['customer']} asks for a refund of {rupees(order['amount'])} "
                     f"for order {order['order_id']} ({order['product']}).\n\n"
                     f"See the photo and answer here: {SITE_URL}/owner"))
        print(f"[email] owner told about order {order['order_id']}")
    except Exception as e:
        print(f"[email] failed for order {order['order_id']}: {type(e).__name__}: {e}")
