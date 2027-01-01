import boto3
from botocore.config import Config

config = Config(
    connect_timeout=5,
    read_timeout=10,
    retries={"max_attempts": 5, "mode": "standard"},
)
boto3.client("s3", region_name="ap-southeast-1", config=config).put_object(
    Bucket="YOUR-BUCKET-NAME",
    Key="heartbeat/ping",
    Body=b"ok",
)
print("Heartbeat sent")
