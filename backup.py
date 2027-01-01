import subprocess
import tarfile
from datetime import datetime
from pathlib import Path

import boto3

BUCKET = "YOUR-BUCKET-NAME"
REGION = "ap-southeast-1"
CONTAINER = "uptime-kuma"
SOURCES = [
    "/var/lib/docker/volumes/uptime-kuma/_data",
    "/etc/netplan",
    "/etc/apt/sources.list.d",
    "/home/stanpy/homelab-backup/terraform/terraform.tfstate",
]
DEST = Path("/var/backups/homelab")


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    DEST.chmod(0o700)
    archive = DEST / f"homelab-{datetime.now():%Y%m%d-%H%M%S}.tar.gz"

    # Stop the app briefly so its database is copied cleanly
    subprocess.run(["docker", "stop", CONTAINER], check=True)
    try:
        with tarfile.open(archive, "w:gz") as tar:
            for source in SOURCES:
                tar.add(source)
    finally:
        subprocess.run(["docker", "start", CONTAINER], check=True)

    print(f"Saved {archive} ({archive.stat().st_size / 1024:.0f} KB)")

    key = f"backups/{archive.name}"
    boto3.client("s3", region_name=REGION).upload_file(str(archive), BUCKET, key)
    print(f"Uploaded to s3://{BUCKET}/{key}")


if __name__ == "__main__":
    main()
