terraform {
  backend "s3" {
    bucket       = "tfstate-ecs-fargate-cicd-786888028496"
    key          = "infra/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
