# ECommerce Store on Google Cloud

This root supports optional [catalog and invoice storage](docs/storage.md) and a Firestore trial. It creates no services by default. The private GCS state bucket must exist before a live plan. CI uses a mock Google provider with the backend disabled.

The target is six Cloud Run services with request billing, minimum zero instances and maximum one per service. The [store inventory](releases/store.json) selects the six Docker Hub digests from [portfolio-2026-11-26](https://github.com/MichalBoczula/ECommerceStore.Terraform/blob/HEAD/releases/portfolio.json). Verify public pulls before rollout. The inventory excludes agents, Pact and LiveDocs. The optional fulfillment job will reuse Payments with scheduling off by default.

## Local checks

Run from the root with Terraform 1.13.5.

```powershell
terraform fmt -check -recursive
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```

## DEV setup

Use an existing billing-enabled project. For a new state bucket, set the two values below and run the storage commands once. Skip bucket creation if you already have a private state bucket. Keep the bucket outside this state and restrict access to Terraform operators.

```powershell
$project = "replace-with-project-id"
$bucket = "$project-ecommerce-tfstate"
gcloud auth login
gcloud auth application-default login
gcloud services enable serviceusage.googleapis.com storage.googleapis.com --project=$project
gcloud storage buckets create "gs://$bucket" --project=$project --location=europe-west1 --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update "gs://$bucket" --versioning
if (!(Test-Path terraform.tfvars)) {
  (Get-Content terraform.tfvars.example) -replace 'replace-with-project-id', $project | Set-Content terraform.tfvars
}
terraform init -reconfigure -backend-config="bucket=$bucket"
terraform plan
```

Confirm project ID and region in terraform.tfvars. To trial the first database, set `firestore_services = ["users"]`, review the [compatibility checklist](docs/firestore.md), then run `terraform plan -out=dev.tfplan`. Expect one API enablement and one database in a fresh project. Use `terraform apply dev.tfplan` only after reviewing the plan. Removing a protected database from the set will be blocked. For intentional deletion, first review backups, change both deletion protections in a separate apply and inspect the subsequent removal plan.

## Rollout order

1. Verify Users with Firestore, then add Orders and Payments databases and test their transactions.
2. Provision [Cloud SQL Express](docs/sql.md) for Products and verify migrations during the Products rollout. Enable the storage buckets and verify the photo URLs. Update Azure-specific photo references and the invoice storage implementation.
3. Deploy Products and Users, then Orders, Payments, BFF and Web. Preserve the Web /backend proxy and restrict direct backend access. Validate checkout with seeded data.
4. Configure Stripe sandbox, then test a manual fulfillment job and private PDF download before enabling any schedule.

SQL is off by default. This increment does not deploy Cloud Run, a scheduler or an application login.
