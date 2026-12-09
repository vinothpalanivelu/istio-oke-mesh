terraform {
  required_version = ">= 1.5"
  required_providers {
    oci = { source = "oracle/oci" }
  }
}
variable "region" {
  default = "us-ashburn-1"
}
provider "oci" {
  region = var.region
}
