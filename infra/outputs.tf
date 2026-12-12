output "ecr_repository_url" {
    value = aws_ecr_repository.app.repository_url
}
output "s3_bucket_name" {
    value = aws_s3_bucket.submissions.bucket
}

output "app_endpoints" {
  value = aws_ecs_express_gateway_service.app.ingress_paths
}

output "github_actions_role_arn" {
    value = aws_iam_role.github_actions.arn
}