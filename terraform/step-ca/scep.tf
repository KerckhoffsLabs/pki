# The SCEP RA key (docs/intune.md): the one private key outside KMS, since KMS can't decrypt what
# SCEP devices send. Terraform creates the secret but never its value, so the key isn't in the state:
# store it with `aws secretsmanager put-secret-value`. The Secrets Store CSI Driver's AWS provider
# reads it with step-ca's role and mounts it into step-ca's pod.

resource "aws_secretsmanager_secret" "scep_ra" {
  count       = var.scep_enabled ? 1 : 0
  name        = "step-ca/scep-ra-key"
  description = "step-ca SCEP RA key (PEM), mounted into step-ca by the Secrets Store CSI Driver"
}

resource "aws_iam_role_policy" "step_ca_scep_ra" {
  count = var.scep_enabled ? 1 : 0
  name  = "step-ca-scep-ra"
  role  = aws_iam_role.step_ca.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_secretsmanager_secret.scep_ra[0].arn
    }]
  })
}
