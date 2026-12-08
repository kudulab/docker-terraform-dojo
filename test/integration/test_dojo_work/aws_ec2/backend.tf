terraform {
  required_version = "= 1.17.2"

  required_providers {
    aws = {
      version = "= 6.73.0"
    }
    null = {
      version = "= 3.3.2"
    }
    # Simply for the sake of verification
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "= 3.4.0"
    }
  }
}
