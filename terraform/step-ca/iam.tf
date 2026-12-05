# step-ca's identity in AWS: a role its pods get through EKS Pod Identity, with no static keys.

resource "aws_iam_role" "step_ca" {
  name = "step-ca"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

# Signing with the intermediate key (and its disaster-recovery replicas), nothing else. It takes
# effect because the key policy keeps EnableIamPolicies.
resource "aws_iam_role_policy" "step_ca_kms" {
  name = "step-ca-kms"
  role = aws_iam_role.step_ca.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Sign", "kms:GetPublicKey"]
      Resource = concat([aws_kms_key.intermediate.arn], var.intermediate_replica_key_arns)
    }]
  })
}

# Binds the role to the chart's ServiceAccount, named after the Helm release.
resource "aws_eks_pod_identity_association" "step_ca" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account
  role_arn        = aws_iam_role.step_ca.arn
}
