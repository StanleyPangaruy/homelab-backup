terraform {
  required_providers {
    aws     = { source = "hashicorp/aws" }
    archive = { source = "hashicorp/archive" }
  }
}

provider "aws" {
  region = "ap-southeast-1"
}

variable "bucket_name" { type = string }
variable "alert_email" { type = string }

locals {
  bucket_arn = "arn:aws:s3:::${var.bucket_name}"
  state_key  = "heartbeat/state-tf"
}

# Email alerts
resource "aws_sns_topic" "alerts" {
  name = "homelab-alerts-tf"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Lambda permissions
resource "aws_iam_role" "lambda" {
  name = "homelab-heartbeat-check-tf"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "heartbeat" {
  name = "heartbeat-check"
  role = aws_iam_role.lambda.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "s3:GetObject", Resource = "${local.bucket_arn}/heartbeat/*" },
      { Effect = "Allow", Action = "s3:PutObject", Resource = "${local.bucket_arn}/${local.state_key}" },
      { Effect = "Allow", Action = "s3:ListBucket", Resource = local.bucket_arn },
      { Effect = "Allow", Action = "sns:Publish", Resource = aws_sns_topic.alerts.arn },
    ]
  })
}

# Lambda function
data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/../heartbeat/lambda_function.py"
  output_path = "${path.module}/lambda.zip"
}

resource "aws_lambda_function" "check" {
  function_name    = "homelab-heartbeat-check-tf"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.13"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 15

  environment {
    variables = {
      BUCKET    = var.bucket_name
      TOPIC_ARN = aws_sns_topic.alerts.arn
      STATE_KEY = local.state_key
    }
  }
}

# Run every 5 minutes
resource "aws_cloudwatch_event_rule" "schedule" {
  name                = "homelab-heartbeat-tf"
  schedule_expression = "rate(5 minutes)"
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule = aws_cloudwatch_event_rule.schedule.name
  arn  = aws_lambda_function.check.arn
}

resource "aws_lambda_permission" "events" {
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.check.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.schedule.arn
}
