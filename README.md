# ECS Fargate CI/CD with Terraform

A containerized Apache web app on **AWS ECS Fargate** behind an **Application Load Balancer**, with **CPU-based auto scaling** and a **CodePipeline** (GitHub → CodeBuild → manual approval → rolling deploy). All infrastructure is Terraform.

**Stack:** Terraform (AWS provider ~> 5.0), ECS Fargate, ALB, ECR, Application Auto Scaling, CodePipeline, CodeBuild, CodeConnections, S3, CloudWatch Logs.

## Architecture

```mermaid
flowchart LR
  U[User] -->|CNAME| ALB[ALB - 2 AZ]
  ALB -->|/health| TG[Target Group - ip]
  TG --> SVC[ECS Service - Fargate<br/>min 2 / desired 2 / max 4]
  SVC --> T[Tasks]
  ECR[(ECR)] --> T
  GH[GitHub push] --> CP[CodePipeline]
  CP --> CB[CodeBuild] --> ECR
  CB --> AP[Manual approval] --> SVC
  AS[Auto Scaling<br/>CPU target 30%] --> SVC
```

## Prerequisites

- Terraform >= 1.6, AWS CLI, Docker, `bash`
- AWS credentials with admin-like access to the target account
- An S3 bucket for remote state, created **outside** Terraform and referenced in `terraform/backend.tf`
- A GitHub repository (default in `variables.tf`: `github_repository`)

## Deploy

```bash
./scripts/deploy.sh
```

It runs `init`, creates only the ECR repository (`-target`), pushes the first image, applies the rest, and prints the outputs.

### Manual steps

1. **Authorize the GitHub connection.** The CodeConnections resource is created in `PENDING` state. In the console: *Developer Tools → Settings → Connections → Update pending connection*, sign in to GitHub and authorize. OAuth cannot be automated. Until then the pipeline's Source stage fails.
2. **Create the CNAME.** At your DNS provider, point `finalcomputacion.kiboagenda.com` to the `dns_cname_target` output. The domain is not managed in this AWS account.

## Test

- Open `app_domain_url` (or `app_url`) and refresh: the task ID and AZ alternate.
- Scale out: `./scripts/load-test.sh http://<alb-dns> 200 600`, then watch the service grow from 2 to 4 tasks.
- Self-healing: stop a task (`aws ecs stop-task`); the service replaces it while the app stays up.
- CI/CD: edit `app/index.html.template`, push to `main`, approve in the pipeline, see the change live.

## Destroy

```bash
./scripts/destroy.sh
```

It does not remove the remote state bucket or the DNS record.

## Design decisions and trade-offs

- **Fargate over EC2.** No instances to patch or capacity to size; the cluster is only a logical grouping. Trade-off: higher price per vCPU and less control (no host access).
- **State bucket created outside Terraform.** Terraform cannot store state in a bucket it has not created yet, and destroying the infra must not delete its own state. Trade-off: one manual bootstrap step.
- **`assign_public_ip` instead of a NAT Gateway.** Tasks need to reach ECR and CloudWatch; a NAT costs per hour plus per GB. Trade-off: tasks hold public IPs, mitigated by a security group that only admits the ALB.
- **Security groups chained by SG, not CIDR.** The task SG accepts traffic only from the ALB's SG, so nothing can reach a task directly even knowing its IP. Trade-off: couples the two groups.
- **`ignore_changes = [desired_count, task_definition]`.** Auto Scaling owns the task count and the pipeline owns which image runs; Terraform owns the rest. Without it, `terraform apply` would undo scaling and deployments. Trade-off: Terraform no longer detects drift in those two fields.
- **CPU target of 30%, not 50%.** With 2 tasks, one saturated task averages ~50%, so a 50% target would never scale during a demo. Trade-off: scales earlier than a production workload would want.
- **Default VPC, HTTP only.** Fewer moving parts; no ACM certificate or DNS validation. Not production-grade.

## Notes

Final project for a cloud computing course.
