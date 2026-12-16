##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  key_alias = var.prefix != "" ? format("%s/%s", var.prefix, local.system_name) : format("kmskey/%s", local.system_name)

  # Resolved here because module tests cannot read the arguments of a child module.
  key_settings = {
    description      = try(var.config.description, "KMS key - ${local.system_name}")
    key_usage        = try(var.config.key_usage, "ENCRYPT_DECRYPT")
    deletion_window  = try(var.config.deletion_window, 30)
    rotation_enabled = try(var.config.rotation.enabled, true)
    rotation_period  = try(var.config.rotation.period, 90)
  }
}

module "this" {
  source                            = "terraform-aws-modules/kms/aws"
  version                           = "~> 4.2"
  description                       = local.key_settings.description
  key_usage                         = local.key_settings.key_usage
  deletion_window_in_days           = local.key_settings.deletion_window
  aliases                           = try(var.config.aliases, [local.key_alias])
  key_administrators                = try(var.config.policy.administrators, [])
  key_service_roles_for_autoscaling = try(var.config.policy.service_roles_for_autoscaling, [])
  key_users                         = try(var.config.policy.users, [])
  key_service_users                 = try(var.config.policy.service_users, [])
  grants                            = try(var.config.grants, {})
  enable_key_rotation               = local.key_settings.rotation_enabled
  rotation_period_in_days           = local.key_settings.rotation_period
  key_statements                    = try(var.config.statements, [])
  tags                              = local.all_tags
}

