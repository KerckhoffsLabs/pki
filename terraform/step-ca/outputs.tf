output "root_key_id" {
  description = "ID of the root CA key (ROOT_KEY_ID in docs/pki-setup.md). null without a root key (path B)."
  value       = one(aws_kms_key.root[*].key_id)
}

output "root_key_arn" {
  description = "ARN of the root CA key. null without a root key (path B)."
  value       = one(aws_kms_key.root[*].arn)
}

output "intermediate_key_id" {
  description = "ID of the intermediate CA key (INT_KEY_ID in docs/pki-setup.md)."
  value       = aws_kms_key.intermediate.key_id
}

output "intermediate_key_arn" {
  description = "ARN of the intermediate CA key."
  value       = aws_kms_key.intermediate.arn
}

output "intermediate_key_uri" {
  description = "KMS URI of the intermediate key, for step and the chart's kms.intermediateKey (INT_KEY_URI)."
  value       = "awskms:key-id=${aws_kms_key.intermediate.key_id}"
}

output "step_ca_role_arn" {
  description = "IAM role step-ca's pods get through EKS Pod Identity."
  value       = aws_iam_role.step_ca.arn
}

output "db_host" {
  description = "Address of the RDS instance, for the chart's db.host."
  value       = aws_db_instance.step_ca.address
}

output "db_master_secret_arn" {
  description = "Secrets Manager secret holding the RDS master user's credentials (JSON: username, password)."
  value       = one(aws_db_instance.step_ca.master_user_secret[*].secret_arn)
}

output "db_stepca_secret_arn" {
  description = "Secrets Manager secret holding the stepca role's password (a plain string)."
  value       = aws_secretsmanager_secret.stepca.arn
}

output "scep_ra_secret_arn" {
  description = "Secrets Manager secret for the SCEP RA key (step-ca/scep-ra-key). null without scep_enabled."
  value       = one(aws_secretsmanager_secret.scep_ra[*].arn)
}
