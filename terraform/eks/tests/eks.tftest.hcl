# Plan-only tests against a mocked AWS provider: `terraform test` from this directory.

mock_provider "aws" {}

variables {
  cluster_name         = "t"
  subnet_ids           = ["subnet-a", "subnet-b"]
  admin_principal_arns = ["arn:aws:iam::111111111111:role/admin"]
}

run "cluster_uses_api_auth_without_creator_admin" {
  command = plan

  assert {
    condition     = aws_eks_cluster.this.access_config[0].authentication_mode == "API"
    error_message = "The cluster must use access entries only (authentication mode API)."
  }
  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions == false
    error_message = "The cluster creator must not get admin rights implicitly."
  }
  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].subnet_ids == toset(var.subnet_ids)
    error_message = "The cluster must use the given subnets."
  }
}

run "addons_installed" {
  command = plan

  assert {
    condition     = toset(keys(aws_eks_addon.this)) == toset(["coredns", "eks-pod-identity-agent", "kube-proxy", "vpc-cni"])
    error_message = "The add-ons must be exactly vpc-cni, coredns, kube-proxy and eks-pod-identity-agent."
  }
}

run "admins_get_cluster_admin" {
  command = plan

  assert {
    condition     = toset(keys(aws_eks_access_entry.admin)) == toset(var.admin_principal_arns)
    error_message = "Each admin principal must get an access entry."
  }
  assert {
    condition = alltrue([
      for a in aws_eks_access_policy_association.admin :
      a.policy_arn == "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy" && a.access_scope[0].type == "cluster"
    ])
    error_message = "Admins must get AmazonEKSClusterAdminPolicy at cluster scope."
  }
}

run "node_role_policies" {
  command = plan

  assert {
    condition = toset([for a in aws_iam_role_policy_attachment.node : a.policy_arn]) == toset([
      "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
      "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
      "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
    ])
    error_message = "The node role must have exactly the worker, CNI and ECR read-only policies."
  }
}

run "lbc_pod_identity" {
  command = plan

  assert {
    condition     = aws_eks_pod_identity_association.load_balancer_controller.namespace == "kube-system"
    error_message = "The controller's association must be in kube-system."
  }
  assert {
    condition     = aws_eks_pod_identity_association.load_balancer_controller.service_account == "aws-load-balancer-controller"
    error_message = "The controller's association must be for its ServiceAccount."
  }
  assert {
    condition = (
      jsondecode(aws_iam_role.load_balancer_controller.assume_role_policy).Statement[0].Principal.Service == "pods.eks.amazonaws.com" &&
      toset(jsondecode(aws_iam_role.load_balancer_controller.assume_role_policy).Statement[0].Action) == toset(["sts:AssumeRole", "sts:TagSession"])
    )
    error_message = "The controller's role must trust EKS Pod Identity."
  }
}

run "subnets_required" {
  command = plan

  variables {
    subnet_ids = []
  }

  expect_failures = [var.subnet_ids]
}
