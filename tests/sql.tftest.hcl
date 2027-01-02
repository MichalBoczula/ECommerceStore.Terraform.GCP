mock_provider "google" {}

variables {
  project_id = "ecommerce-test-dev"
}

run "sql_off_by_default" {
  command = plan
  assert {
    condition     = length(google_project_service.products_sql) == 0 && length(google_compute_network.store) == 0 && length(google_sql_database_instance.products) == 0 && length(google_sql_database.products) == 0 && output.products_sql == null
    error_message = "Default plans must leave the entire SQL stack off."
  }
}

run "require_password" {
  command = plan
  variables { products_sql_enabled = true }
  expect_failures = [var.products_sql_admin_password]
}

run "private_express" {
  command = plan
  variables {
    products_sql_enabled        = true
    products_sql_admin_password = "Mock-Only-For-Tests42!"
  }
  assert {
    condition     = length(google_project_service.products_sql) == 3 && length(google_service_networking_connection.sql) == 1 && google_compute_global_address.sql[0].purpose == "VPC_PEERING" && !google_sql_database_instance.products[0].settings[0].ip_configuration[0].ipv4_enabled && google_sql_database_instance.products[0].settings[0].ip_configuration[0].ssl_mode == "ENCRYPTED_ONLY"
    error_message = "Require private services access and encrypted connections without a public IP."
  }
  assert {
    condition     = google_sql_database_instance.products[0].database_version == "SQLSERVER_2022_EXPRESS" && google_sql_database_instance.products[0].settings[0].tier == "db-custom-1-3840" && google_sql_database_instance.products[0].settings[0].availability_type == "ZONAL" && google_sql_database_instance.products[0].settings[0].disk_size == 10 && !google_sql_database_instance.products[0].settings[0].disk_autoresize && google_sql_database_instance.products[0].settings[0].activation_policy == "ALWAYS"
    error_message = "Use the small single-zone Express configuration for DEV."
  }
  assert {
    condition     = output.products_sql.database == "products" && google_sql_database.products[0].deletion_policy == "PREVENT" && google_sql_database_instance.products[0].deletion_protection && google_sql_database_instance.products[0].settings[0].deletion_protection_enabled
    error_message = "Protect the Products database and its instance."
  }
}

run "stop_compute_keep_database" {
  command = plan
  variables {
    products_sql_enabled        = true
    products_sql_running        = false
    products_sql_admin_password = "Mock-Only-For-Tests42!"
  }
  assert {
    condition     = google_sql_database_instance.products[0].settings[0].activation_policy == "NEVER" && length(google_sql_database.products) == 1 && output.products_sql.instance == "products-dev"
    error_message = "Stopping must retain the database and instance."
  }
}
