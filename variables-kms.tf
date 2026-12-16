##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

## Path placed before <system_name> in the default alias. For example, "myorg/devops" creates
# alias/myorg/devops/<system_name>. Ignored when config.aliases is set.
#
# prefix: "myorg/devops"          # (Optional) Alias path prefix, without "alias/". Default: "", which uses "kmskey".
variable "prefix" {
  description = "(Optional) Path placed before <system_name> in the default KMS key alias, without the alias/ prefix. Ignored when config.aliases is set. Default: \"\", which uses kmskey."
  type        = string
  default     = ""
}

# config:                         # (Optional) KMS key configuration object. Default: {}.
#   description: "Application encryption key" # (Optional) Key description. Default: "KMS key - <system_name>".
#
##   The module always creates a symmetric key (SYMMETRIC_DEFAULT) and has no setting for the
#   key spec. AWS KMS accepts only ENCRYPT_DECRYPT for symmetric keys, and rejects SIGN_VERIFY,
#   GENERATE_VERIFY_MAC and KEY_AGREEMENT when the key is created.
#
#   key_usage: "ENCRYPT_DECRYPT"  # (Optional) Cryptographic use of the key. Valid value: ENCRYPT_DECRYPT. Default: ENCRYPT_DECRYPT.
#   deletion_window: 30           # (Optional) Days AWS waits before it deletes a key scheduled for deletion: 7-30. Default: 30.
#
##   Alias names, without the "alias/" prefix. The module adds it, so "my-app-key" creates
#   alias/my-app-key, while "alias/my-app-key" would create alias/alias/my-app-key.
#   This list replaces the default alias, and [] creates no alias.
#
#   aliases:                      # (Optional) Alias names. Default: ["<prefix>/<system_name>"].
#     - "my-app-key"
#
##   IAM principals granted access in the key policy. These statements are added to the default
#   statement, which lets the account root user, and so IAM policies in the account, control
#   the key. AWS KMS rejects the key policy if a principal does not exist.
#
#   policy:                       # (Optional) Key policy principals. Default: {}.
#     administrators:             # (Optional) IAM ARNs that can manage the key, but not encrypt or decrypt with it. Default: [].
#       - "arn:aws:iam::123456789012:role/KeyAdminRole"
#     users:                      # (Optional) IAM ARNs that can encrypt, decrypt, re-encrypt and generate data keys. Default: [].
#       - "arn:aws:iam::123456789012:role/AppRole"
#     service_users:              # (Optional) IAM ARNs that can manage grants, only for AWS services integrated with KMS. Default: [].
#       - "arn:aws:iam::123456789012:role/ServiceRole"
#     service_roles_for_autoscaling: # (Optional) Auto Scaling service-linked role ARNs, for encrypted EBS volumes. Default: [].
#       - "arn:aws:iam::123456789012:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
#
##   Automatic key rotation, enabled by default. AWS Security Hub CSPM control KMS.4 requires it
#   on customer managed keys. Setting enabled to false makes the key NON-COMPLIANT with that
#   control, so do it only with a documented exception.
#
#   rotation:                     # (Optional) Automatic key rotation settings. Default: {}.
#     enabled: true               # (Optional) Rotate the key automatically: true | false. Default: true.
#     period: 90                  # (Optional) Days between rotations: 90-2560. Default: 90.
#
##   Grants to create on the key, as a map. Each map key is a name you choose, and is used as
#   the grant name when the name setting is omitted.
#
#   grants:                       # (Optional) Map of KMS grants. Default: {}.
#     app:
#       grantee_principal: "arn:aws:iam::123456789012:role/AppRole" # (Required) IAM ARN that receives the grant.
#
##       Operations the grant allows on a symmetric key are Encrypt, Decrypt, GenerateDataKey,
#       GenerateDataKeyWithoutPlaintext, GenerateDataKeyPair, GenerateDataKeyPairWithoutPlaintext,
#       ReEncryptFrom, ReEncryptTo, CreateGrant, RetireGrant and DescribeKey.
#
#       operations:               # (Required) KMS operations the grant allows.
#         - "Decrypt"
#         - "GenerateDataKey"
#       name: "app-grant"         # (Optional) Grant name. Default: the map key.
#       retiring_principal: "arn:aws:iam::123456789012:role/KeyAdminRole" # (Optional) IAM ARN that can retire the grant. Default: null.
#       retire_on_delete: false   # (Optional) On destroy, retire the grant (true) or revoke it (false). Default: false.
#       grant_creation_tokens: [] # (Optional) Grant tokens used when creating the grant. Default: null.
#
##       Limits the grant to requests with a matching encryption context. In one list item, set
#       either encryption_context_equals or encryption_context_subset, not both.
#
#       constraints:              # (Optional) Encryption context constraints. Default: null.
#         - encryption_context_equals: # (Optional) The request context must match this map exactly. Default: null.
#             department: "finance"
#         - encryption_context_subset: # (Optional) The request context must include this map. Default: null.
#             project: "ledger"
#
##   Extra key policy statements. In a key policy, the resource "*" means this key.
#   In one statement, set actions or not_actions, resources or not_resources, and principals
#   or not_principals, but not both of a pair.
#
#   statements:                   # (Optional) Additional key policy statements. Default: [].
#     - sid: "AllowCloudWatchLogs" # (Optional) Statement ID, unique in the key policy. Default: null.
#       effect: "Allow"           # (Optional) Statement effect: Allow | Deny. Default: Allow.
#       actions:                  # (Optional) KMS actions the statement applies to. Default: null.
#         - "kms:Encrypt*"
#         - "kms:Decrypt*"
#         - "kms:ReEncrypt*"
#         - "kms:GenerateDataKey*"
#         - "kms:Describe*"
#       not_actions: []           # (Optional) Applies to every action except these. Default: null.
#       resources:                # (Optional) Resources the statement applies to. Use "*". Default: null.
#         - "*"
#       not_resources: []         # (Optional) Applies to every resource except these. Default: null.
#       principals:               # (Optional) Principals the statement applies to. Default: null.
#         - type: "Service"       # (Required) Principal type: AWS | Service | Federated | CanonicalUser | *.
#           identifiers:          # (Required) Principal identifiers, such as ARNs or service names.
#             - "logs.us-east-1.amazonaws.com"
#       not_principals: []        # (Optional) Applies to every principal except these. Same format as principals. Default: null.
#       condition:                # (Optional) Conditions that must all be met. Default: null.
#         - test: "ArnLike"       # (Required) IAM condition operator.
#           variable: "kms:EncryptionContext:aws:logs:arn" # (Required) Condition context key.
#           values:               # (Required) Values to compare with the context key.
#             - "arn:aws:logs:us-east-1:123456789012:*"
variable "config" {
  description = "(Optional) KMS key configuration: description, usage, deletion window, aliases, key policy principals, rotation, grants and extra policy statements. Automatic rotation is enabled unless rotation.enabled is false. Default: {}."
  type        = any
  default     = {}
}
