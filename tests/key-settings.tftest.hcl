##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

# Plans offline: the AWS provider renders the real key policy with dummy credentials, and the
# two data sources that call AWS are overridden.
provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
}

override_data {
  target = data.aws_region.current
  values = { region = "us-east-1" }
}

override_data {
  target = module.this.data.aws_caller_identity.current
  values = { account_id = "123456789012" }
}

variables {
  org = {
    organization_name = "Example"
    organization_unit = "Platform"
    environment_type  = "Development"
    environment_name  = "Dev"
  }
}

# These tests check the values resolved in local.key_settings. They cannot check that main.tf
# passes them to the key, because the upstream module does not output them.
run "defaults" {
  command = plan

  assert {
    condition     = local.key_settings.description == "KMS key - platform-dev-development-001-usea1"
    error_message = "The default description must contain the system name."
  }

  assert {
    condition     = local.key_settings.key_usage == "ENCRYPT_DECRYPT"
    error_message = "The default key usage must be ENCRYPT_DECRYPT."
  }

  assert {
    condition     = local.key_settings.deletion_window == 30
    error_message = "The default deletion window must be 30 days."
  }

  assert {
    condition     = local.key_settings.rotation_enabled == true
    error_message = "Rotation must be enabled by default (Security Hub CSPM control KMS.4)."
  }

  assert {
    condition     = local.key_settings.rotation_period == 90
    error_message = "The default rotation period must be 90 days."
  }

  assert {
    condition     = length(module.this.grants) == 0
    error_message = "No grants must be created by default."
  }
}

run "custom_settings" {
  command = plan

  variables {
    config = {
      description     = "Application encryption key"
      key_usage       = "ENCRYPT_DECRYPT"
      deletion_window = 7
      rotation        = { enabled = true, period = 365 }
    }
  }

  assert {
    condition = local.key_settings == {
      description      = "Application encryption key"
      key_usage        = "ENCRYPT_DECRYPT"
      deletion_window  = 7
      rotation_enabled = true
      rotation_period  = 365
    }
    error_message = "Every configured key setting must replace its default."
  }
}

run "rotation_period_only_keeps_rotation_enabled" {
  command = plan

  variables {
    config = { rotation = { period = 180 } }
  }

  assert {
    condition     = local.key_settings.rotation_enabled == true && local.key_settings.rotation_period == 180
    error_message = "Setting only rotation.period must leave rotation enabled."
  }
}

run "rotation_opt_out" {
  command = plan

  variables {
    config = { rotation = { enabled = false } }
  }

  assert {
    condition     = local.key_settings.rotation_enabled == false
    error_message = "rotation.enabled = false must disable rotation."
  }
}

# A scaffolded inputs.yaml can contain a section with all of its keys still commented, which
# YAML decodes as null.
run "null_sections_use_defaults" {
  command = plan

  variables {
    config = { policy = null, rotation = null }
  }

  assert {
    condition     = local.key_settings.rotation_enabled == true && local.key_settings.rotation_period == 90
    error_message = "A null rotation section must keep rotation enabled with the default period."
  }

  assert {
    condition     = [for s in jsondecode(module.this.key_policy).Statement : s.Sid] == ["Default"]
    error_message = "A null policy section must add no statements."
  }
}
