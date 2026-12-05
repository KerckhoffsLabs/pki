# Documentation

How to deploy and configure the step-ca certificate authority from this repository.

Read in this order:

1. [architecture.md](architecture.md): the pieces, where configuration lives, how local
   differs from production, the design rules, and what's out of scope.
2. [pki-setup.md](pki-setup.md): the one-time creation of the CA's keys (in KMS) and certificates.
   It's used by both environment guides.
3. One of the environment guides:
   - [local-development.md](local-development.md): everything on minikube, with Postgres and a
     local AWS KMS emulator (Floci);
   - [production-aws.md](production-aws.md): EKS, AWS KMS and RDS for PostgreSQL.
4. [administration.md](administration.md): managing admins and provisioners on a running CA.
5. [intune.md](intune.md), if Intune-managed devices need certificates: SCEP enrollment through the
   scep-intune bridge. [local-development.md](local-development.md#scep-with-the-intune-mock) runs
   the same flow locally against an Intune mock.

Other files:

- `dev/postgres.yaml`, `dev/floci.yaml` and `dev/intune-mock.yaml`: the local infrastructure
  used by the local guide.
- `../helm/step-ca/` and `../helm/step-intune/`: the Helm charts, each with `values-local.yaml`
  and `values-production.example.yaml`.
