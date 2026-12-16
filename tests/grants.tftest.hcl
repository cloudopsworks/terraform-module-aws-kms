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

run "grants" {
  command = plan

  variables {
    config = {
      grants = {
        app = {
          grantee_principal = "arn:aws:iam::123456789012:role/AppRole"
          operations        = ["Decrypt", "GenerateDataKey"]
        }
        ledger = {
          name               = "ledger-grant"
          grantee_principal  = "arn:aws:iam::123456789012:role/LedgerRole"
          operations         = ["Encrypt"]
          retiring_principal = "arn:aws:iam::123456789012:role/KeyAdminRole"
          retire_on_delete   = true
          constraints        = [{ encryption_context_equals = { department = "finance" } }]
        }
      }
    }
  }

  assert {
    condition     = toset(keys(module.this.grants)) == toset(["app", "ledger"])
    error_message = "One grant must be created for each map key."
  }

  assert {
    condition = (
      module.this.grants["app"].name == "app" &&
      module.this.grants["app"].grantee_principal == "arn:aws:iam::123456789012:role/AppRole" &&
      module.this.grants["app"].operations == toset(["Decrypt", "GenerateDataKey"])
    )
    error_message = "A minimal grant must use its map key as the name and keep its principal and operations."
  }

  assert {
    condition = (
      module.this.grants["ledger"].name == "ledger-grant" &&
      module.this.grants["ledger"].retiring_principal == "arn:aws:iam::123456789012:role/KeyAdminRole" &&
      module.this.grants["ledger"].retire_on_delete == true &&
      one(module.this.grants["ledger"].constraints).encryption_context_equals == tomap({ department = "finance" })
    )
    error_message = "Optional grant settings must reach the grant."
  }
}
