# GCP-TF-03 • Products SQL Server

Complete the [DEV setup](../README.md#dev-setup) first. This optional deployment matches the Products SQL Server 2022 engine and the Azure database name `products`. It creates an empty database. EF migrations and the seeded catalog run during Products deployment.

## Cost and network

Cloud SQL Enterprise is the Google service edition. SQL Server Express is the database edition. The [smallest dedicated configuration](https://docs.cloud.google.com/sql/docs/sqlserver/machine-series-overview) has one vCPU and 3.75 GB RAM. Express has a [zero license rate](https://cloud.google.com/sql/pricing). Budget for compute during running hours and 10 GB of regional SSD storage even when stopped. Check pricing for your region before applying. This option has no automatic idle shutdown or wake-up.

This disposable DEV instance is single-zone. Automated backups and disk growth are off. Monitor free space and export valuable data separately. Deletion protection does not recover lost rows.

A dedicated VPC reserves 10.80.1.0/24 for private services access and 10.80.0.0/26 for future Cloud Run Direct VPC egress. Check for overlaps before applying. The instance requires encrypted connections and has no public IP. No NAT gateway or continuously running connector is created. A laptop without VPC routing cannot connect directly.

## First deployment

Leave `products_sql_enabled = false` to skip SQL. To provision, use these values in private terraform.tfvars and leave unrelated settings unchanged.

```hcl
products_sql_enabled          = true
products_sql_running          = true
products_sql_password_version = 1
```

Use PowerShell 7. Keep the administrator credential in a password manager. Supply a unique 16–128 character password with uppercase, lowercase, digits and symbols. The ephemeral input goes to the provider's write-only field. Keep it available for both the plan and the saved-plan apply. Re-supply it for subsequent operations while SQL is enabled.

```powershell
$env:TF_VAR_products_sql_admin_password = Read-Host "SQL Server admin password" -MaskInput
terraform plan -out=products.tfplan
terraform show products.tfplan
```

Expect nine new managed resources for SQL alone, including three API registrations, network, subnet, peering range, private connection, instance and database. Check for unexpected changes before continuing.

```powershell
terraform apply products.tfplan
Remove-Item Env:TF_VAR_products_sql_admin_password
terraform output products_sql
$project = "replace-with-project-id"
gcloud sql instances describe products-dev --project=$project --format="yaml(databaseVersion,settings.tier,settings.activationPolicy,ipAddresses,settings.ipConfiguration.sslMode)"
gcloud sql databases list --instance=products-dev --project=$project
```

Verify SQLSERVER_2022_EXPRESS, private addressing only, ENCRYPTED_ONLY and a products database. Remove the environment variable even if deployment is cancelled. To rotate the password, supply the replacement and increment products_sql_password_version while running.

## Stop and resume

After initial creation, keep products_sql_enabled true and set **products_sql_running = false**. Repeat the plan and apply steps. Expect an in-place activation policy change to NEVER with no deletions. Confirm with the describe command. Set running back to true and reapply before using Products. A [stopped instance](https://docs.cloud.google.com/sql/docs/sqlserver/start-stop-restart-instance) cannot serve queries. Setting enabled to false requests removal, which deletion protection blocks.

## Products integration

In the Cloud Run task, use the output network and subnet with private ranges routing. Create a separate Products login limited to the products database. Pass ConnectionStrings__ProductCatalogDb through Secret Manager and configure TLS trust. Never give the application the administrator password. Validate Database__ApplyMigrations=true, /health/ready and /mobile-phones?amount=15 against the pinned image before declaring runtime compatibility.
