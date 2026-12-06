# Local development on Floci (docs/local-development.md).
cluster_name = "step-ca-local"
# RSA: the Intune walkthrough needs it (Windows and Intune can't verify ECDSA CA signatures).
key_spec_root         = "RSA_2048"
key_spec_intermediate = "RSA_2048"
# The Intune walkthrough's RA key secret.
scep_enabled = true
# Local data is thrown away with Floci's volume.
db_deletion_protection   = false
db_backup_retention_days = 0
