resource "google_firestore_database" "store" {
  for_each                            = var.firestore_services
  project                             = var.project_id
  name                                = local.database_ids[each.key]
  location_id                         = var.region
  type                                = "FIRESTORE_NATIVE"
  database_edition                    = "ENTERPRISE"
  firestore_data_access_mode          = "DATA_ACCESS_MODE_DISABLED"
  mongodb_compatible_data_access_mode = "DATA_ACCESS_MODE_ENABLED"
  delete_protection_state             = "DELETE_PROTECTION_ENABLED"
  deletion_policy                     = "PREVENT"
  depends_on                          = [google_project_service.firestore]
}

output "firestore_databases" {
  description = "Non-secret database IDs, keyed by consuming service."
  value       = { for key, db in google_firestore_database.store : key => db.name }
}
