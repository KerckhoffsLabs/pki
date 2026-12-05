data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

# The cluster from terraform/eks, found by name: its subnets and security group place the database.
data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

locals {
  account_root = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"

  db_subnet_ids = length(var.db_subnet_ids) > 0 ? var.db_subnet_ids : tolist(data.aws_eks_cluster.this.vpc_config[0].subnet_ids)
  db_allowed_security_group_ids = (
    length(var.db_allowed_security_group_ids) > 0
    ? var.db_allowed_security_group_ids
    : [data.aws_eks_cluster.this.vpc_config[0].cluster_security_group_id]
  )
}
