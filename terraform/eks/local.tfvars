# Local development on Floci (docs/local-development.md). subnet_ids comes from TF_VAR_subnet_ids,
# which that guide writes to floci.env: Floci's default subnets.
cluster_name           = "step-ca-local"
endpoint_public_access = true
# Floci serves the cluster's API on localhost only.
endpoint_public_access_cidrs = ["0.0.0.0/0"]
node_min_size                = 1
node_max_size                = 1
node_desired_size            = 1
# The administrator created by the guide, whose access key floci.env sets.
admin_principal_arns = ["arn:aws:iam::000000000000:user/admin"]
