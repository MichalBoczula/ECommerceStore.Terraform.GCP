variable "project_id" {
  type     = string
  nullable = false
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use the GCP project ID, without a project path."
  }
}

variable "region" {
  type    = string
  default = "europe-west1"
}

variable "firestore_services" {
  description = "Services with a dedicated Firestore Enterprise database. Enable users first to test driver compatibility."
  type        = set(string)
  default     = []
  nullable    = false
  validation {
    condition     = alltrue([for k in var.firestore_services : contains(["users", "orders", "payments"], k)])
    error_message = "Only users, orders and payments use the MongoDB API."
  }
}

locals {
  store_images = jsondecode(file("${path.module}/releases/store.json"))
  database_ids = {
    users    = "ecommerce-store-users-db"
    orders   = "ecommerce-store-invoice-db"
    payments = "ecommerce-store-payments-db"
  }
}

resource "google_project_service" "firestore" {
  count              = length(var.firestore_services) > 0 ? 1 : 0
  project            = var.project_id
  service            = "firestore.googleapis.com"
  disable_on_destroy = false
}
