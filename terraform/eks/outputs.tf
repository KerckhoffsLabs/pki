output "cluster_name" {
  description = "Name of the EKS cluster."
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "URL of the Kubernetes API."
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_security_group_id" {
  description = "The security group EKS created for the cluster, carried by the managed nodes."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "load_balancer_controller_role_arn" {
  description = "IAM role of the AWS Load Balancer Controller, given to its ServiceAccount through Pod Identity."
  value       = aws_iam_role.load_balancer_controller.arn
}

output "update_kubeconfig_command" {
  description = "Command that adds the cluster to your kubeconfig."
  value       = "aws eks update-kubeconfig --name ${aws_eks_cluster.this.name}"
}
