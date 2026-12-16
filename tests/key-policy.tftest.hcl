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

run "default_policy" {
  command = plan

  assert {
    condition = jsondecode(module.this.key_policy).Statement == [{
      Sid       = "Default"
      Effect    = "Allow"
      Action    = "kms:*"
      Resource  = "*"
      Principal = { AWS = "arn:aws:iam::123456789012:root" }
    }]
    error_message = "The default key policy must contain only the account root statement."
  }
}

run "each_principal_list_reaches_its_own_statement" {
  command = plan

  variables {
    config = {
      policy = {
        administrators                = ["arn:aws:iam::123456789012:role/Admin"]
        users                         = ["arn:aws:iam::123456789012:role/User"]
        service_users                 = ["arn:aws:iam::123456789012:role/Service"]
        service_roles_for_autoscaling = ["arn:aws:iam::123456789012:role/Scaling"]
      }
    }
  }

  assert {
    condition = { for s in jsondecode(module.this.key_policy).Statement : s.Sid => s.Principal.AWS } == {
      Default                         = "arn:aws:iam::123456789012:root"
      KeyAdministration               = "arn:aws:iam::123456789012:role/Admin"
      KeyUsage                        = "arn:aws:iam::123456789012:role/User"
      KeyServiceUsage                 = "arn:aws:iam::123456789012:role/Service"
      KeyServiceRolesASG              = "arn:aws:iam::123456789012:role/Scaling"
      KeyServiceRolesASGPersistentVol = "arn:aws:iam::123456789012:role/Scaling"
    }
    error_message = "Each principal list must reach its own key policy statement."
  }

  assert {
    condition = length(setintersection(
      one([for s in jsondecode(module.this.key_policy).Statement : s.Action if s.Sid == "KeyAdministration"]),
      ["kms:*", "kms:Encrypt", "kms:Decrypt"]
    )) == 0
    error_message = "Administrators must not receive encrypt or decrypt access."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(module.this.key_policy).Statement :
      s.Condition.Bool["kms:GrantIsForAWSResource"] == "true"
      if contains(["KeyServiceUsage", "KeyServiceRolesASGPersistentVol"], s.Sid)
    ])
    error_message = "Service principals must create grants only for AWS resources."
  }
}

run "custom_statements" {
  command = plan

  variables {
    config = {
      statements = [
        {
          sid        = "AllowCloudWatchLogs"
          actions    = ["kms:Decrypt*"]
          resources  = ["*"]
          principals = [{ type = "Service", identifiers = ["logs.us-east-1.amazonaws.com"] }]
          condition = [{
            test     = "ArnLike"
            variable = "kms:EncryptionContext:aws:logs:arn"
            values   = ["arn:aws:logs:us-east-1:123456789012:*"]
          }]
        },
        {
          sid            = "DenyOthers"
          effect         = "Deny"
          not_actions    = ["kms:DescribeKey"]
          resources      = ["*"]
          not_principals = [{ type = "AWS", identifiers = ["arn:aws:iam::123456789012:root"] }]
        },
      ]
    }
  }

  assert {
    condition = jsondecode(module.this.key_policy).Statement[1] == {
      Sid       = "AllowCloudWatchLogs"
      Effect    = "Allow"
      Action    = "kms:Decrypt*"
      Resource  = "*"
      Principal = { Service = "logs.us-east-1.amazonaws.com" }
      Condition = { ArnLike = { "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:us-east-1:123456789012:*" } }
    }
    error_message = "A custom statement must keep its principal and condition, with Allow as the default effect."
  }

  assert {
    condition = jsondecode(module.this.key_policy).Statement[2] == {
      Sid          = "DenyOthers"
      Effect       = "Deny"
      NotAction    = "kms:DescribeKey"
      Resource     = "*"
      NotPrincipal = { AWS = "arn:aws:iam::123456789012:root" }
    }
    error_message = "A custom statement must support Deny, not_actions and not_principals."
  }
}
