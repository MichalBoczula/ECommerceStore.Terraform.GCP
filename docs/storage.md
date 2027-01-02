# GCP-TF-02 • Catalog photos and invoices

Complete the [DEV setup](../README.md#dev-setup) first. Use the same project and region as the backend setup. The existing Terraform state bucket is independent of both application buckets.

Set `storage_enabled = true` in your private terraform.tfvars. Leave the Firestore settings unchanged. In a fresh project the storage increment adds 63 resources, including two regional Standard buckets, one IAM grant and 60 objects. Use a project that permits public reads for the photos. If an organization policy blocks public access, the grant will fail. Leave invoice and state protections intact.

```powershell
terraform plan -out=storage.tfplan
terraform show storage.tfplan
# Apply only after reviewing the plan.
terraform apply storage.tfplan
$base = terraform output -raw photo_base_url
$invoices = terraform output -raw invoice_bucket_name
```

## Verify after apply

Use PowerShell 7 from the repository root. Check an anonymous download against the original file, then check the invoice bucket's public access prevention setting using your operator identity.

```powershell
$path = 'Apple iPhone 16 128GB Biały/Main.webp'
$url = "$base/" + (($path.Split('/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/')
$temp = New-TemporaryFile
try {
  Invoke-WebRequest -Uri $url -OutFile $temp.FullName -ErrorAction Stop
  if ((Get-FileHash $temp.FullName).Hash -ne (Get-FileHash "assets/photos/$path").Hash) { throw 'Photo mismatch' }
} finally {
  Remove-Item $temp.FullName
}
$policy = gcloud storage buckets describe "gs://$invoices" --format="value(public_access_prevention)"
if ($LASTEXITCODE -ne 0 -or $policy -ne 'enforced') { throw 'Check invoice access prevention' }
```

## Data and access

The [source snapshot](https://github.com/MichalBoczula/ECommerceStore.Terraform/tree/bacf649e5f5ad6c197d991028b4c42d1c9d12856/assets/photos) supplies four WebP views for each of 15 phones. Keep the decoded paths under assets/photos. The URL uses the bucket root without an extra photos directory. The photo reader role permits anonymous object reads by name. Never place private files in that bucket. Only bundled WebP files are uploaded. The catalog can be restored from Git, so its bucket disables soft delete.

Invoices have enforced public access prevention, a seven-day soft delete window and no anonymous IAM grant. Deleted invoice data can incur storage charges during recovery. No runtime identity is granted access yet. Orders will need a GCS provider and scoped permissions. Products still returns Azure seed URLs until the catalog integration step.

Setting storage_enabled back to false plans deletion of managed photos and buckets. It is not a sleep switch. Nonempty buckets with unmanaged objects such as invoice PDFs block deletion because force_destroy is false.
