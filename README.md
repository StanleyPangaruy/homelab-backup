# Homelab Backup to AWS S3

![Checks](https://github.com/StanleyPangaruy/homelab-backup/actions/workflows/checks.yml/badge.svg)

Automated daily backups of a self-hosted Uptime Kuma server to Amazon S3.

```mermaid
flowchart LR
    T[systemd timer] --> P[Python script]
    K[Uptime Kuma in Docker] --> P
    P --> L[Local archive]
    L --> S[(Private S3 bucket)]
```

## Built with
Ubuntu Server, Docker, Python (boto3), systemd, AWS S3 and IAM

## How it works
1. Stops the container briefly so the database is copied cleanly
2. Archives the app data and server config
3. Restarts the container, even if archiving fails
4. Uploads the archive to S3, where it expires after 30 days

## Security
- The IAM user can only upload to one folder and cannot read or delete
- The bucket blocks all public access
- Credentials are never stored in this repo

## Restore test
I downloaded a backup from S3, extracted it, and started a second container
from it on another port. All monitors and history were recovered.

## Outage alerts
Uptime Kuma can't send alerts when the home internet is down, so AWS watches from outside.

```mermaid
flowchart LR
    V[Home server] -- every 5 min --> S[(S3 heartbeat)]
    E[EventBridge] -- every 5 min --> F[Lambda]
    F -- checks age --> S
    F -- status changed --> N[SNS email]
```

If no heartbeat arrives for 15 minutes, I get one email, and another when it recovers.
I tested it by stopping the heartbeat and confirming the alert.

## Infrastructure as code
The alert system (Lambda, EventBridge, SNS, and IAM) is defined in `terraform/`.

1. Create `terraform/terraform.tfvars` with `bucket_name` and `alert_email`
2. Run `terraform init`, `terraform plan`, then `terraform apply`

## Server setup with Ansible
The Ubuntu server (packages, Docker, Uptime Kuma, scripts, and timers) is defined in `ansible/`.

1. Copy `ansible/vars.example.yml` to `ansible/vars.yml` and set the bucket name
2. Run `sudo ansible-playbook playbook.yml` inside `ansible/`
3. Add the AWS key to `/root/.aws/credentials`

## Metrics

![Grafana dashboard](docs/grafana.png)


![Grafana dashboard](docs/grafana.png)

Prometheus collects server metrics from Node Exporter every 15 seconds, and Grafana displays them.
Only Grafana is reachable on the home network. The setup is in `monitoring/`.

After a rebuild, import Grafana dashboard ID `1860`.
