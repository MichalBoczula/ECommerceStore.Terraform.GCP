variable "products_sql_enabled" {
  description = "Provision the paid Products SQL instance and its private network. Keep enabled when stopped."
  type        = bool
  default     = false
  nullable    = false
}

variable "products_sql_running" {
  description = "Start with true to create the database. Set false after provisioning to stop compute."
  type        = bool
  default     = true
  nullable    = false
}

variable "products_sql_admin_password" {
  description = "Supply the SQL Server administrator password through TF_VAR_products_sql_admin_password."
  type        = string
  sensitive   = true
  ephemeral   = true
  default     = null

  validation {
    condition     = !var.products_sql_enabled || try(length(trimspace(var.products_sql_admin_password)) >= 16 && length(var.products_sql_admin_password) <= 128, false)
    error_message = "When SQL is enabled, supply a strong 16–128 character password through TF_VAR_products_sql_admin_password."
  }
}

variable "products_sql_password_version" {
  description = "Increment when rotating the write-only SQL administrator password."
  type        = number
  default     = 1
  nullable    = false
  validation {
    condition     = var.products_sql_password_version >= 1 && floor(var.products_sql_password_version) == var.products_sql_password_version
    error_message = "Use a positive integer for the password version."
  }
}

resource "google_project_service" "products_sql" {
  for_each           = var.products_sql_enabled ? toset(["compute.googleapis.com", "servicenetworking.googleapis.com", "sqladmin.googleapis.com"]) : toset([])
  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

resource "google_compute_network" "store" {
  count                   = var.products_sql_enabled ? 1 : 0
  project                 = var.project_id
  name                    = "ecommerce-dev"
  auto_create_subnetworks = false
  depends_on              = [google_project_service.products_sql]
}

resource "google_compute_subnetwork" "products" {
  count         = var.products_sql_enabled ? 1 : 0
  project       = var.project_id
  name          = "products-run-dev"
  region        = var.region
  network       = google_compute_network.store[0].id
  ip_cidr_range = "10.80.0.0/26"
}

resource "google_compute_global_address" "sql" {
  count         = var.products_sql_enabled ? 1 : 0
  project       = var.project_id
  name          = "products-private-services-dev"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = "10.80.1.0"
  prefix_length = 24
  network       = google_compute_network.store[0].id
}

resource "google_service_networking_connection" "sql" {
  count                   = var.products_sql_enabled ? 1 : 0
  network                 = google_compute_network.store[0].id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.sql[0].name]
}

resource "google_sql_database_instance" "products" {
  count                    = var.products_sql_enabled ? 1 : 0
  project                  = var.project_id
  region                   = var.region
  name                     = "products-dev"
  database_version         = "SQLSERVER_2022_EXPRESS"
  root_password_wo         = var.products_sql_admin_password
  root_password_wo_version = tostring(var.products_sql_password_version)
  deletion_protection      = true
  depends_on               = [google_service_networking_connection.sql]

  settings {
    edition                     = "ENTERPRISE"
    tier                        = "db-custom-1-3840"
    availability_type           = "ZONAL"
    activation_policy           = var.products_sql_running ? "ALWAYS" : "NEVER"
    deletion_protection_enabled = true
    disk_type                   = "PD_SSD"
    disk_size                   = 10
    disk_autoresize             = false

    backup_configuration {
      enabled = false
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.store[0].id
      ssl_mode        = "ENCRYPTED_ONLY"
    }
  }
}

resource "google_sql_database" "products" {
  count           = var.products_sql_enabled ? 1 : 0
  project         = var.project_id
  instance        = google_sql_database_instance.products[0].name
  name            = "products"
  deletion_policy = "PREVENT"
}

output "products_sql" {
  description = "Non-secret connection metadata for the Products deployment."
  value = var.products_sql_enabled ? {
    instance   = google_sql_database_instance.products[0].name
    database   = google_sql_database.products[0].name
    private_ip = google_sql_database_instance.products[0].private_ip_address
    network    = google_compute_network.store[0].name
    subnet     = google_compute_subnetwork.products[0].name
    port       = 1433
  } : null
}
