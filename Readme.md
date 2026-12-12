# S3 Form Drop

A containerized web application hosted on AWS that accepts user text submissions through a browser form and stores each entry as a timestamped JSON object in a private Amazon S3 bucket. All cloud infrastructure is defined as code with Terraform, with automated container deployments via GitHub Actions and post-deploy health verification through n8n.

## What It Does

1. **Web Interface:** Serves a lightweight HTML form where users enter a name and message.
2. **S3 Persistence:** On submission, the Flask backend serializes the input with a UTC timestamp and unique ID into a JSON file and uploads it to a private S3 bucket under `submissions/<timestamp>-<id>.json`.
3. **Health Monitoring:** Exposes a dedicated `/health` endpoint used by AWS load balancer health checks and post-deployment verification.

## Architecture & Stack

| Layer | Technology | Role |
|---|---|---|
| **Application** | Python, Flask, Jinja2, Gunicorn, Boto3 | Renders HTML templates, handles form submissions, and writes JSON objects to S3 |
| **Containerization** | Docker, Amazon ECR | Packages the Flask app and stores versioned container images (with scan-on-push enabled) |
| **Compute & Networking** | Amazon ECS Express Mode (Fargate) | Runs the container behind a managed HTTPS endpoint with load balancing and health checks |
| **Storage** | Amazon S3 | Private object storage with public access blocked for all form submissions |
| **Infrastructure as Code** | Terraform (`hashicorp/aws`) | Provisions S3, ECR, ECS Express Mode, and least-privilege IAM roles |
| **CI/CD** | GitHub Actions, AWS IAM OIDC | Builds, tags, and pushes images to ECR and rolls out updates to ECS without static AWS keys |

## Application Endpoints

- `GET /` — Renders the HTML submission form (`templates/index.html`).
- `POST /submit` — Validates form fields, writes the JSON payload to S3, and returns confirmation with the generated object key.
- `GET /health` — Returns `{"status": "ok"}` with HTTP `200` for container and uptime checks.

## Automated Delivery & Verification

- **Keyless AWS Authentication:** GitHub Actions authenticates to AWS using OpenID Connect (OIDC) scoped strictly to the repository's `main` branch, assuming a dedicated IAM role with permissions limited to ECR pushes and ECS service deployments.
- **Automated Rollouts:** Changes pushed under `app/` build a new Linux/AMD64 image tagged with both the Git commit SHA and `latest`, push to Amazon ECR, trigger a rolling ECS deployment, and wait for service stability.
- **Automated Smoke Testing:** Once ECS stabilizes, the workflow calls a header-authenticated n8n webhook that checks the live `/health` (and `/`) endpoints and routes pass/fail notifications.