mock_provider "google" {}

variables {
  project_id = "ecommerce-test-dev"
}

run "empty_by_default" {
  command = plan
  assert {
    condition     = length(google_project_service.firestore) == 0 && length(google_firestore_database.store) == 0
    error_message = "Default plans must leave Firestore off."
  }
  assert {
    condition     = toset(keys(local.store_images)) == toset(["products", "users", "orders", "payments", "web", "bff"]) && alltrue([for image in local.store_images : can(regex("^docker[.]io/mb0101/[a-z0-9-]+@sha256:[0-9a-f]{64}$", image))])
    error_message = "Keep the six store images pinned to Docker Hub digests."
  }
}

run "users_only" {
  command = plan
  variables { firestore_services = ["users"] }
  assert {
    condition     = length(google_project_service.firestore) == 1 && length(google_firestore_database.store) == 1 && output.firestore_databases.users == "ecommerce-store-users-db"
    error_message = "The Users trial must provision only the Users database."
  }
}

run "managed_mongo" {
  command = plan
  variables { firestore_services = ["users", "orders", "payments"] }
  assert {
    condition = length(google_firestore_database.store) == 3 && output.firestore_databases.orders == "ecommerce-store-invoice-db" && output.firestore_databases.payments == "ecommerce-store-payments-db" && alltrue([
      for db in google_firestore_database.store : db.database_edition == "ENTERPRISE" && db.mongodb_compatible_data_access_mode == "DATA_ACCESS_MODE_ENABLED" && db.delete_protection_state == "DELETE_PROTECTION_ENABLED"
    ])
    error_message = "Keep separate protected databases with the MongoDB API."
  }
}

run "reject_unrelated_services" {
  command = plan
  variables { firestore_services = ["products"] }
  expect_failures = [var.firestore_services]
}
