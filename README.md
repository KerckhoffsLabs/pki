# PKI

A private certificate authority based on [step-ca](https://smallstep.com/docs/step-ca/), running on
Kubernetes with its keys in AWS KMS and its data in PostgreSQL.

| Path | Contents |
| --- | --- |
| `images/step-ca` | Hardened step-ca image (static, non-root, with `step-kms-plugin`) |
| `images/step-intune` | scep-intune, the bridge that validates SCEP enrollments with Microsoft Intune |
| `images/intune-mock` | Intune mock, for local development and tests only (built in CI, never published) |
| `helm/step-ca` | Helm chart for step-ca |
| `helm/step-intune` | Helm chart for the scep-intune bridge |
| `docs/` | Deployment and configuration guides |
| `.github/workflows` | CI for images, charts and docs; release of images and charts to GHCR |
| `mise.toml` | CLI tools used by the docs and chart tests |

Start with [docs/README.md](docs/README.md).

## Chart tests

```bash
mise install
# Pinned release. Helm 4 can't verify a plugin installed from Git, hence --verify=false.
helm plugin install https://github.com/helm-unittest/helm-unittest --version v1.2.1 --verify=false
for chart in step-ca step-intune; do
  helm unittest helm/$chart && helm/$chart/tests/checksum.sh
done
```

## License

[MIT](LICENSE) © KerckhoffsLabs and contributors
