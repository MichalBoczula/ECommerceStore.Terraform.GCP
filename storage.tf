variable "storage_enabled" {
  description = "Create the two DEV buckets and publish the bundled catalog photos."
  type        = bool
  default     = false
  nullable    = false
}

locals {
  photo_dir   = "${path.module}/assets/photos"
  photo_paths = fileset(local.photo_dir, "**/*.webp")
}

# The GCS backend already requires storage.googleapis.com in this project.
resource "google_storage_bucket" "photos" {
  count                       = var.storage_enabled ? 1 : 0
  project                     = var.project_id
  name                        = "${var.project_id}-store-photos"
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "inherited"
  force_destroy               = false

  # The repository is the recovery source for these reproducible assets.
  soft_delete_policy {
    retention_duration_seconds = 0
  }

  lifecycle {
    precondition {
      condition     = length(local.photo_paths) > 0
      error_message = "Restore assets/photos before deploying the catalog."
    }
  }
}

resource "google_storage_bucket_iam_member" "photo_reader" {
  count  = var.storage_enabled ? 1 : 0
  bucket = google_storage_bucket.photos[0].name
  role   = "roles/storage.legacyObjectReader"
  member = "allUsers"
}

resource "google_storage_bucket_object" "photo" {
  for_each      = var.storage_enabled ? local.photo_paths : toset([])
  bucket        = google_storage_bucket.photos[0].name
  name          = each.key
  source        = "${local.photo_dir}/${each.key}"
  content_type  = "image/webp"
  cache_control = "public, max-age=3600"
}

resource "google_storage_bucket" "invoices" {
  count                       = var.storage_enabled ? 1 : 0
  project                     = var.project_id
  name                        = "${var.project_id}-store-invoices"
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  soft_delete_policy {
    retention_duration_seconds = 604800
  }
}

output "photo_base_url" {
  description = "Public catalog origin. Append the encoded relative photo path."
  value       = var.storage_enabled ? "https://storage.googleapis.com/${google_storage_bucket.photos[0].name}" : null
}

output "invoice_bucket_name" {
  description = "Private bucket for the future Orders storage provider."
  value       = one(google_storage_bucket.invoices[*].name)
}
