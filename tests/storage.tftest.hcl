mock_provider "google" {}

variables {
  project_id = "ecommerce-test-dev"
}

run "no_storage_by_default" {
  command = plan
  assert {
    condition     = length(google_storage_bucket.photos) == 0 && length(google_storage_bucket.invoices) == 0 && length(google_storage_bucket_object.photo) == 0 && length(google_storage_bucket_iam_member.photo_reader) == 0
    error_message = "The default plan must not create buckets, objects or public grants."
  }
}

run "storage_only" {
  command = plan
  variables { storage_enabled = true }
  assert {
    condition     = length(google_firestore_database.store) == 0 && output.invoice_bucket_name == "ecommerce-test-dev-store-invoices" && output.photo_base_url == "https://storage.googleapis.com/ecommerce-test-dev-store-photos"
    error_message = "Storage is independent of Firestore and uses project-specific names."
  }
  assert {
    condition     = google_storage_bucket.invoices[0].public_access_prevention == "enforced" && google_storage_bucket.invoices[0].uniform_bucket_level_access && !google_storage_bucket.invoices[0].force_destroy && google_storage_bucket.invoices[0].soft_delete_policy[0].retention_duration_seconds == 604800
    error_message = "Invoices need public access prevention, bucket IAM, seven-day recovery and no forced purge."
  }
  assert {
    condition     = google_storage_bucket.photos[0].uniform_bucket_level_access && google_storage_bucket.photos[0].public_access_prevention == "inherited" && google_storage_bucket_iam_member.photo_reader[0].bucket == google_storage_bucket.photos[0].name && google_storage_bucket_iam_member.photo_reader[0].role == "roles/storage.legacyObjectReader" && google_storage_bucket_iam_member.photo_reader[0].member == "allUsers"
    error_message = "Only the catalog bucket should grant anonymous object reads."
  }
  assert {
    condition = length(google_storage_bucket_object.photo) == 60 && contains(keys(google_storage_bucket_object.photo), "Apple iPhone 16 128GB Biały/Main.webp") && alltrue([
      for path, obj in google_storage_bucket_object.photo : obj.bucket == google_storage_bucket.photos[0].name && obj.name == path && obj.content_type == "image/webp" && startswith(filebase64(obj.source), "UklGR") && alltrue([
        for view in ["Back", "Front", "Main", "Side"] : contains(local.photo_paths, "${dirname(path)}/${view}.webp")
      ])
    ])
    error_message = "Preserve the 15 seeded phones and four WebP views at their original object paths."
  }
}
