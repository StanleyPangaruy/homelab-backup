import os
from datetime import datetime, timezone

import boto3

s3 = boto3.client("s3")
sns = boto3.client("sns")
BUCKET = os.environ["BUCKET"]
TOPIC_ARN = os.environ["TOPIC_ARN"]
MAX_AGE_MINUTES = 15
STATE_KEY = os.environ.get("STATE_KEY", "heartbeat/state")


def lambda_handler(event, context):
    last = s3.head_object(Bucket=BUCKET, Key="heartbeat/ping")["LastModified"]
    age = (datetime.now(timezone.utc) - last).total_seconds() / 60
    status = "DOWN" if age > MAX_AGE_MINUTES else "UP"

    try:
        obj = s3.get_object(Bucket=BUCKET, Key=STATE_KEY)
        previous = obj["Body"].read().decode()
    except s3.exceptions.NoSuchKey:
        previous = "UP"

    # Email only when the status changes
    if status != previous:
        sns.publish(
            TopicArn=TOPIC_ARN,
            Subject=f"Homelab is {status}",
            Message=f"Last heartbeat was {age:.0f} minutes ago.",
        )
        s3.put_object(Bucket=BUCKET, Key=STATE_KEY, Body=status.encode())

    return {"status": status, "age_minutes": round(age, 1)}
