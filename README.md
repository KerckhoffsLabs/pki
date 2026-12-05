# PKI

[![GitHub release](https://img.shields.io/github/release/KerckhoffsLabs/pki.svg)](https://github.com/KerckhoffsLabs/pki/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=KerckhoffsLabs_pki&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=KerckhoffsLabs_pki)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/KerckhoffsLabs/pki/badge)](https://scorecard.dev/viewer/?uri=github.com/KerckhoffsLabs/pki)

A private certificate authority based on [step-ca](https://smallstep.com/docs/step-ca/), running on
Kubernetes with its keys in AWS KMS and its data in PostgreSQL. Optionally, Microsoft
Intune-managed devices get certificates from it over SCEP, through the
[scep-intune](https://github.com/KerckhoffsLabs/scep-intune) bridge.

The same Helm charts run locally on minikube, with an AWS KMS emulator and an Intune mock, and in
production on AWS; only the values differ.

```text
admins, services ──HTTPS──▶ step-ca ──▶ AWS KMS (CA keys: sign only, never exported)
devices ──SCEP──▶ step-ca      │   └──▶ PostgreSQL (provisioners, admins, issued certificates)
                               └──HTTPS──▶ scep-intune bridge ──▶ Microsoft Intune
```

> **Status.** The local setup, including the whole Intune enrollment flow against the mock, is
> tested end to end. The production guides haven't been run against AWS and a real Intune tenant
> yet: expect to adjust details on the first run.

## Contents

| Path | Contents |
| --- | --- |
| `images/step-ca` | Hardened step-ca image (static, non-root, with `step-kms-plugin`) |
| `images/step-intune` | scep-intune, the bridge that validates SCEP enrollments with Microsoft Intune |
| `images/intune-mock` | Intune mock, for local development and tests only (built in CI, never published) |
| `helm/step-ca` | Helm chart for step-ca |
| `helm/step-intune` | Helm chart for the scep-intune bridge |
| `docs/` | Deployment and configuration guides, below |
| `.github/workflows` | CI for images, charts and docs; release of images and charts to GHCR |
| `mise.toml` | CLI tools used by the docs and chart tests |

Each release publishes the images as `ghcr.io/kerckhoffslabs/pki/<image>:<version>` and the charts
as `oci://ghcr.io/kerckhoffslabs/pki/charts/<chart>`, already pointing at their image. The charts
in this repository have a placeholder image (`ghcr.io/OWNER/REPO/...`): set `image.repository` and
`image.tag` when installing from a checkout.

## Documentation

Read in this order:

1. [architecture.md](docs/architecture.md): the pieces, where configuration lives, how local
   differs from production, the design rules, and what's out of scope.
2. [pki-setup.md](docs/pki-setup.md): the one-time creation of the CA's keys (in KMS) and
   certificates. It's used by both environment guides.
3. One of the environment guides:
   - [local-development.md](docs/local-development.md): everything on minikube, with Postgres and a
     local AWS KMS emulator (Floci);
   - [production-aws.md](docs/production-aws.md): EKS, AWS KMS and RDS for PostgreSQL.
4. [administration.md](docs/administration.md): managing admins and provisioners on a running CA.
5. [intune.md](docs/intune.md), if Intune-managed devices need certificates: SCEP enrollment
   through the scep-intune bridge.
   [local-development.md](docs/local-development.md#scep-with-the-intune-mock) runs the same flow
   locally against an Intune mock.

The local infrastructure used by the local guide is in `docs/dev/` (`postgres.yaml`, `floci.yaml`,
`intune-mock.yaml`). Each chart has a `values-local.yaml` and a `values-production.example.yaml`.

## Chart tests

```bash
mise install
# Pinned release. Helm 4 can't verify a plugin installed from Git, hence --verify=false.
helm plugin install https://github.com/helm-unittest/helm-unittest --version v1.2.1 --verify=false
for chart in step-ca step-intune; do
  helm unittest helm/$chart && helm/$chart/tests/checksum.sh
done
```

## Security

Report vulnerabilities privately, as described in [SECURITY.md](SECURITY.md). Never in a public
issue.

## License

[MIT](LICENSE) © KerckhoffsLabs and contributors
