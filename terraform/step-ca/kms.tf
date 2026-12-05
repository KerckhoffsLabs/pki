# The CA's keys. Their private halves never leave KMS. The certificates are made from them by hand,
# with `step certificate create` (docs/pki-setup.md).
#
# prevent_destroy: Terraform refuses any plan that would delete or replace a key, such as
# `terraform destroy` or a changed key spec. Deleting a key ends the PKI: every certificate it
# signed has to be replaced. To really delete one, remove prevent_destroy on purpose.
#
# Both key policies keep AWS's default statement (EnableIamPolicies), which lets IAM policies in
# this account grant access to the key: that's what makes the step-ca role's policy work, and it
# keeps the administrators' access. Without it a mistake could lock everyone out of the key.

resource "aws_kms_key" "intermediate" {
  description              = "${var.ca_name} intermediate CA"
  customer_master_key_spec = var.key_spec_intermediate
  key_usage                = "SIGN_VERIFY"
  multi_region             = true
  deletion_window_in_days  = 30

  # The step-ca role may sign and read the public key, nothing else.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnableIamPolicies"
        Effect    = "Allow"
        Principal = { AWS = local.account_root }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "StepCaSigns"
        Effect    = "Allow"
        Principal = { AWS = aws_iam_role.step_ca.arn }
        Action    = ["kms:Sign", "kms:GetPublicKey"]
        Resource  = "*"
      },
    ]
  })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "intermediate" {
  name          = "alias/step-ca-intermediate"
  target_key_id = aws_kms_key.intermediate.key_id
}

# Path A only (create_root_key). Disabled except for the ceremony and renewals (root_key_enabled).
resource "aws_kms_key" "root" {
  count = var.create_root_key ? 1 : 0

  description              = "${var.ca_name} root CA"
  customer_master_key_spec = var.key_spec_root
  key_usage                = "SIGN_VERIFY"
  multi_region             = true
  deletion_window_in_days  = 30
  is_enabled               = var.root_key_enabled

  # An explicit deny wins over any IAM policy: step-ca can never use the root, even if someone
  # later grants its role too much.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnableIamPolicies"
        Effect    = "Allow"
        Principal = { AWS = local.account_root }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "NeverStepCa"
        Effect    = "Deny"
        Principal = { AWS = aws_iam_role.step_ca.arn }
        Action    = "kms:*"
        Resource  = "*"
      },
    ]
  })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "root" {
  count = var.create_root_key ? 1 : 0

  name          = "alias/step-ca-root"
  target_key_id = aws_kms_key.root[0].key_id
}
