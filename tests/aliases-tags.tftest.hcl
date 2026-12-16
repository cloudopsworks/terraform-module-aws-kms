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

run "default_alias" {
  command = plan

  assert {
    condition     = [for a in output.kms_key_aliases : a.name] == ["alias/kmskey/platform-dev-development-001-usea1"]
    error_message = "Without a prefix, the only alias must be alias/kmskey/<system_name>."
  }
}

run "prefix_alias" {
  command = plan

  variables {
    prefix = "myorg/devops"
  }

  assert {
    condition     = [for a in output.kms_key_aliases : a.name] == ["alias/myorg/devops/platform-dev-development-001-usea1"]
    error_message = "The prefix must replace kmskey in the default alias."
  }
}

run "custom_aliases_replace_default" {
  command = plan

  variables {
    prefix = "ignored"
    config = { aliases = ["my-app-key", "team/shared-key"] }
  }

  assert {
    condition = { for k, a in output.kms_key_aliases : k => a.name } == {
      "my-app-key"      = "alias/my-app-key"
      "team/shared-key" = "alias/team/shared-key"
    }
    error_message = "Custom aliases must replace the default alias, with alias/ added to each name."
  }
}

run "empty_aliases_create_none" {
  command = plan

  variables {
    config = { aliases = [] }
  }

  assert {
    condition     = length(output.kms_key_aliases) == 0
    error_message = "An empty alias list must create no alias."
  }
}

run "alias_follows_spoke_and_region" {
  command = plan

  variables {
    spoke_def = "042"
  }

  override_data {
    target = data.aws_region.current
    values = { region = "eu-central-1" }
  }

  assert {
    condition     = [for a in output.kms_key_aliases : a.name] == ["alias/kmskey/platform-dev-development-042-euce1"]
    error_message = "The default alias must use the spoke ID and the short region name."
  }
}

run "spoke_def_too_short" {
  command = plan

  variables {
    spoke_def = "1"
  }

  expect_failures = [var.spoke_def]
}

# Checks local.all_tags only: the upstream module does not output the tags set on the key.
run "extra_tags_merge_over_common_tags" {
  command = plan

  variables {
    extra_tags = { team = "security", organization = "Override" }
  }

  assert {
    condition = tomap(local.all_tags) == tomap({
      organization-full-name = "Example Platform Dev Development"
      organization           = "Override"
      organization-unit      = "Platform"
      application-name       = "Dev"
      application-type       = "Development"
      team                   = "security"
    })
    error_message = "extra_tags must be merged over the common tags."
  }
}
