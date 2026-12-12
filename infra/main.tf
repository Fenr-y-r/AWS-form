data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "submissions" {
    bucket =  "${var.project_name}-${data.aws_caller_identity.current.account_id}"
    force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "submissions" {
    bucket = aws_s3_bucket.submissions.id
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
}

resource "aws_ecr_repository" "app" {
    name = var.project_name
    force_delete = true
    image_scanning_configuration {
      scan_on_push = true
    }
}
# --- 3. IAM Execution Role (Allows ECS to pull from ECR & write logs) ---
resource "aws_iam_role" "ecs_execution" {
  name = "${var.project_name}-ecs-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# --- 4. IAM Infrastructure Role (Allows Express Mode to manage ALB, HTTPS & networking) ---
resource "aws_iam_role" "ecs_infrastructure" {
  name = "${var.project_name}-ecs-infra-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_infrastructure" {
  role       = aws_iam_role.ecs_infrastructure.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSInfrastructureRoleforExpressGatewayServices"
}

# --- 5. IAM Task Role (Allows your Flask container to write to S3) ---
resource "aws_iam_role" "ecs_task" {
  name = "${var.project_name}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "s3_write" {
  name = "${var.project_name}-s3-put"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:PutObject"]
      Resource = "${aws_s3_bucket.submissions.arn}/*"
    }]
  })
}

# --- 6. Amazon ECS Express Mode Service ---
resource "aws_ecs_express_gateway_service" "app" {
  service_name            = var.project_name
  execution_role_arn      = aws_iam_role.ecs_execution.arn
  infrastructure_role_arn = aws_iam_role.ecs_infrastructure.arn
  task_role_arn           = aws_iam_role.ecs_task.arn

  cpu               = "256"
  memory            = "512"
  health_check_path = "/health"

  primary_container {
    image          = "${aws_ecr_repository.app.repository_url}:latest"
    container_port = 8080

    environment {
      name  = "AWS_REGION"
      value = var.aws_region
    }
    environment {
      name  = "S3_BUCKET_NAME"
      value = aws_s3_bucket.submissions.bucket
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.ecs_execution,
    aws_iam_role_policy_attachment.ecs_infrastructure,
    aws_iam_role_policy.s3_write
  ]
}