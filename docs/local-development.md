# Local development on minikube

This guide runs the whole CA on minikube:

- **step-ca**, from the image in `images/step-ca`;
- **PostgreSQL**, as its database (`docs/dev/postgres.yaml`);
- **Floci**, an AWS emulator standing in for AWS KMS (`docs/dev/floci.yaml`).

step-ca signs through the same AWS KMS code path as in production. Only an environment variable
(`AWS_ENDPOINT_URL`) points it at Floci instead of AWS. The CA's private keys live inside Floci and
never touch the disk of your machine.

Everything here is for testing only: dummy AWS credentials, a fixed database password, and no TLS
between step-ca and Postgres.

## Prerequisites

- minikube running (`minikube status`), with its default storage class (`kubectl get storageclass`
  shows `standard (default)`). If it's missing:

  ```bash
  minikube addons enable default-storageclass
  minikube addons enable storage-provisioner
  ```

- `kubectl`. If it isn't installed, use minikube's copy: `alias kubectl="minikube kubectl --"`.
- The tools pinned in the repository's `mise.toml` (helm, step, step-kms-plugin, aws CLI), installed
  from the repository root:

  ```bash
  mise install
  ```

- `jq` and `openssl`.

Run the commands from the repository root unless a step says otherwise.

## 1. Build the step-ca image into minikube

```bash
minikube image build -t step-ca:dev images/step-ca
```

This compiles step-ca from source and takes a few minutes. The chart's local values use
`step-ca:dev` with `pullPolicy: Never`, so no registry is involved.

## 2. Start PostgreSQL and Floci

```bash
kubectl apply -f docs/dev/postgres.yaml -f docs/dev/floci.yaml
kubectl rollout status statefulset/postgres statefulset/floci
kubectl get pvc        # postgres-pvc and floci-data should be Bound
```

What this creates:

| Resource | Purpose |
| --- | --- |
| Secret `postgres-secret` | Database user `stepca`, password `changeme-local`, database `stepca` |
| StatefulSet + PVC + Service `postgres` | PostgreSQL 18, data on a 5Gi volume |
| Secret `aws-dummy` | Fake AWS credentials (`test`/`test`); Floci accepts anything |
| StatefulSet + PVC + Service `floci` | Floci 2.4.0 on port 4566, state on a 1Gi volume (`FLOCI_STORAGE_MODE=persistent`) |

Both keep their data across pod restarts and `minikube stop`/`start`. **`minikube delete` erases
it**, including the CA keys in Floci.

The Postgres image only reads `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB` when its volume
is empty. If you had an earlier Postgres with other settings, delete it and its PVC first:

```bash
kubectl delete statefulset postgres && kubectl delete pvc postgres-pvc
```

## 3. Create the PKI in Floci

Open a second terminal for this step and keep it open until step 4. Point the tools at Floci:

```bash
kubectl port-forward svc/floci 4566:4566 &
export AWS_REGION=us-east-1
export AWS_ENDPOINT_URL=http://localhost:4566
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
```

Work in a directory outside the repository:

```bash
mkdir -p ~/step-ca-local && cd ~/step-ca-local
```

Now follow [pki-setup.md](pki-setup.md) from step 1 to step 5, with **path A** (new root). You end
up with `root_ca.crt`, `intermediate_ca.crt`, `admin-provisioner.json`, and `$INT_KEY_URI` set in
your shell. For quick local tests, the defaults in pki-setup.md are fine.

## 4. Install step-ca

Go back to the repository root, in the same shell (it needs `$INT_KEY_URI`):

```bash
cd -          # back to the repository root
PKI=~/step-ca-local
helm install step-ca helm/step-ca -f helm/step-ca/values-local.yaml \
  --set-file certificates.root=$PKI/root_ca.crt \
  --set-file certificates.intermediate=$PKI/intermediate_ca.crt \
  --set kms.intermediateKey="$INT_KEY_URI" \
  --set-json bootstrapAdmin.provisioner="$(cat $PKI/admin-provisioner.json)"
kubectl rollout status deployment/step-ca
```

Keep the release name `step-ca` and the `default` namespace: `values-local.yaml` and
`docs/dev/floci.yaml` use the resulting names (`step-ca.default.svc`, `floci.default.svc`). For
another name or namespace, change `ca.dnsNames`, `kms.endpointUrl` and `db.host` to match.

On its first start step-ca creates its tables in Postgres and moves the `admin` provisioner into
the database. The log shows it:

```bash
kubectl logs deployment/step-ca | grep -E "Migrated|super admin|Serving"
```

Expected:

```text
Migrated JWK provisioner "admin" with admin permissions
Created super admin "step" for JWK provisioner "admin"
Serving HTTPS on :9000 ...
```

## 5. Get a test certificate

Reach the CA from your machine:

```bash
kubectl port-forward svc/step-ca 9443:443 &
```

Use a separate `step` configuration for this CA, so your personal `~/.step` stays untouched:

```bash
export STEPPATH=~/step-ca-local/.step
step ca bootstrap --ca-url https://localhost:9443 \
  --fingerprint "$(step certificate fingerprint ~/step-ca-local/root_ca.crt)"
step ca health
```

`step ca health` prints `ok`. Request a certificate with the `admin` provisioner; `step` asks for
the provisioner password you chose in pki-setup.md:

```bash
step ca certificate test.local test.crt test.key --provisioner admin
step certificate verify test.crt --roots ~/step-ca-local/root_ca.crt && echo OK
step certificate inspect test.crt --short
```

That certificate was signed by the intermediate key inside Floci, through the same KMS API calls
step-ca makes against AWS in production.

Next: [administration.md](administration.md) shows how to add admins and provisioners.

## SCEP with the Intune mock

This runs the whole Intune enrollment flow locally, without Microsoft: step-ca's SCEP provisioner,
the scep-intune bridge (`helm/step-intune`), and the **Intune mock** (`docs/dev/intune-mock.yaml`)
standing in for Entra ID and Intune. A SCEP client (`scepclient`, pinned in `mise.toml`) plays the
device. It's the production setup from [intune.md](intune.md), except for the mock, the
certificates issued by hand and the Secrets created with `kubectl`.

**The CA keys must be RSA** (Windows and Intune require it). If you created the PKI with the
ECDSA defaults, start over with RSA: in step 3, set `KEY_SPEC_ROOT=RSA_2048` and
`KEY_SPEC_INT=RSA_2048`. To throw away the current local CA first, including its files and your
`step` configuration for it:

```bash
helm uninstall step-ca
kubectl delete -f docs/dev/postgres.yaml -f docs/dev/floci.yaml
rm -rf ~/step-ca-local
```

then redo steps 2 to 5.

### 1. Build the bridge and mock images

```bash
minikube image build -t step-intune:dev images/step-intune
minikube image build -t intune-mock:dev images/intune-mock
```

### 2. Issue the RA, bridge and mock certificates

In the PKI shell from step 3 (Floci port-forward and `AWS_*` variables set, `$INT_KEY_URI` known),
in `~/step-ca-local`. All three are signed by the intermediate key in Floci.

The RA certificate, for SCEP. It must be an RSA leaf issued by the intermediate:

```bash
KMS="awskms:region=$AWS_REGION"
cat > ra.tpl <<'EOF'
{
  "subject": {{ toJson .Subject }},
  "keyUsage": ["digitalSignature", "keyEncipherment"],
  "basicConstraints": {"isCA": false}
}
EOF
step certificate create "Intune SCEP RA" ra.crt ra.key --template ra.tpl \
  --ca intermediate_ca.crt --ca-kms "$KMS" --ca-key "$INT_KEY_URI" \
  --kty RSA --size 2048 --not-after 8760h --no-password --insecure
```

TLS certificates for the bridge and the mock, for their Service names:

```bash
for name in step-intune intune-mock; do
  step certificate create "$name.default.svc" $name.crt $name.key --profile leaf \
    --san "$name.default.svc" --bundle \
    --ca intermediate_ca.crt --ca-kms "$KMS" --ca-key "$INT_KEY_URI" \
    --not-after 2160h --no-password --insecure
done
```

### 3. Turn on SCEP in step-ca

Put the RA key and the TLS certificates in Secrets:

```bash
kubectl create secret generic step-ca-scep-ra --from-file=ra.key=ra.key
kubectl create secret tls step-intune-tls --cert=step-intune.crt --key=step-intune.key
kubectl create secret tls intune-mock-tls --cert=intune-mock.crt --key=intune-mock.key
```

From the repository root, turn SCEP on: in `helm/step-ca/values-local.yaml`, uncomment
`enabled: true` under `scep:` (the file already names the RA key Secret). Keeping it in the file,
rather than in a `--set`, means later upgrades with that file keep SCEP on.

```bash
helm upgrade step-ca helm/step-ca --reset-then-reuse-values -f helm/step-ca/values-local.yaml
kubectl rollout status deployment/step-ca
kubectl get service step-ca-scep
```

### 4. Start the mock

```bash
kubectl apply -f docs/dev/intune-mock.yaml
kubectl rollout status deployment/intune-mock
```

### 5. Add the SCEP provisioner and the webhooks

With `kubectl port-forward svc/step-ca 9443:443` running and `STEPPATH` set as in step 5 of the
main walkthrough, from `~/step-ca-local`. Each command asks for the `admin` provisioner's password:

```bash
step ca provisioner add intune --type SCEP \
  --challenge "$(openssl rand -hex 32)" \
  --include-root --encryption-algorithm-identifier 2 \
  --scep-decrypter-certificate-file ra.crt \
  --scep-decrypter-key-uri "softkms:path=/etc/step-ca/scep/ra.key"
step ca provisioner webhook add intune intune-challenge --kind SCEPCHALLENGE --cert-type X509 \
  --url https://step-intune.default.svc/validate | tee webhook-validate.txt
step ca provisioner webhook add intune intune-notify --kind NOTIFYING --cert-type X509 \
  --url https://step-intune.default.svc/notify | tee webhook-notify.txt
```

The provisioner stores only the path of the RA key, which step-ca reads from the mounted Secret.
The random `--challenge` is a safety net: without a challenge webhook, step-ca would otherwise
accept an empty challenge ([intune.md](intune.md#3-scep-provisioner-and-webhooks)).

### 6. Install the bridge

Give the bridge the two webhook secrets. The mock accepts any client secret:

```bash
kubectl create secret generic step-intune-secrets \
  --from-literal=INTUNE_CLIENT_SECRET=local-mock-secret \
  --from-literal=SCEP_VALIDATE_SECRET="$(sed -n 's/^Secret: *//p' webhook-validate.txt)" \
  --from-literal=SCEP_NOTIFY_SECRET="$(sed -n 's/^Secret: *//p' webhook-notify.txt)"
rm webhook-validate.txt webhook-notify.txt
```

From the repository root:

```bash
helm install step-intune helm/step-intune -f helm/step-intune/values-local.yaml
kubectl rollout status deployment/step-intune
```

`values-local.yaml` points the bridge at the mock, makes it trust the local root, and turns on
mutual TLS: the bridge answers `/validate` and `/notify` only to step-ca's own certificate
(`step-ca.default.svc`), and its `starting` log line shows `mtls=true`. Its log also warns that the
Microsoft endpoints aren't Microsoft's: expected here.

### 7. Restart step-ca

step-ca starts its SCEP listener and registers `/scep/intune` only when it starts:

```bash
kubectl rollout restart deployment/step-ca
kubectl rollout status deployment/step-ca
```

Restart the `svc/step-ca` port-forward too: it was attached to the old pod.

### 8. Enroll

Reach the SCEP Service and the mock from your machine:

```bash
kubectl port-forward svc/step-ca-scep 8080:80 &
kubectl port-forward svc/intune-mock 8443:8443 &
curl -s "http://localhost:8080/scep/intune?operation=GetCACaps"
```

The mock decides from the challenge: `reject-...` is refused, anything else is accepted. A valid
enrollment:

```bash
mkdir -p ~/step-ca-local/device && cd ~/step-ca-local/device
scepclient -server-url http://localhost:8080/scep/intune -challenge ok-1234 \
  -private-key device.key -certificate device.crt -cn laptop-01 -key-encipherment-selector
cat device.crt ../intermediate_ca.crt > chain.crt
step certificate verify chain.crt --roots ../root_ca.crt && echo OK
```

`scepclient` saves the certificate alone; the intermediate completes the chain.

A refused one ends with `PKCSReq (19) request failed, failInfo: badRequest (2)` and no
certificate. Run it in an empty directory: `scepclient` reuses a `csr.pem` left in the current
one.

```bash
mkdir -p ~/step-ca-local/device-bad && cd ~/step-ca-local/device-bad
scepclient -server-url http://localhost:8080/scep/intune -challenge reject-1234 \
  -private-key device.key -certificate device.crt -cn laptop-02 -key-encipherment-selector
```

See what "Intune" received: the validation of both challenges, and the success notification with
the thumbprint of `device.crt`:

```bash
curl -s --cacert ../root_ca.crt --resolve intune-mock.default.svc:8443:127.0.0.1 \
  https://intune-mock.default.svc:8443/_mock/requests | jq -c '.[] | {kind, challenge, thumbprint}'
```

To clean up this part: `helm uninstall step-intune`, `kubectl delete -f docs/dev/intune-mock.yaml`,
and delete the three Secrets.

## Connect to the database

```bash
kubectl exec -it postgres-0 -- psql -U stepca -d stepca
```

step-ca stores everything (provisioners, admins, issued certificates, ACME state) in its own tables
there (`\dt`).

## Changing the configuration

Change `helm/step-ca/values-local.yaml` (or add `--set` flags) and upgrade. The pod restarts by
itself when `ca.json` or the certificates change:

```bash
helm upgrade step-ca helm/step-ca --reset-then-reuse-values -f helm/step-ca/values-local.yaml
```

Provisioners and admins are **not** in the values: they live in the database and are managed with
`step ca provisioner` and `step ca admin` (see [administration.md](administration.md)).

## Troubleshooting

| Symptom | Likely cause |
| --- | --- |
| Pod `ErrImageNeverPull` | The image isn't in minikube. Re-run step 1. |
| Log: `error loading AWS config` or KMS `connection refused` | Floci isn't ready: `kubectl get pod floci-0`. |
| Log: `password authentication failed` | Postgres was created with another password. Recreate it (step 2). |
| Log: `error creating first provisioner` / password prompt | `bootstrapAdmin.provisioner` is missing or isn't valid JSON. |
| Pod in `CrashLoopBackOff`, log: `error connecting to PostgreSQL database` | Postgres is down. step-ca keeps restarting and recovers on its own once Postgres is back, though Kubernetes waits longer between retries the longer the outage lasts. |

## Cleanup

```bash
helm uninstall step-ca

# Also remove Postgres, Floci and all their data, including the CA keys:
kubectl delete -f docs/dev/postgres.yaml -f docs/dev/floci.yaml
```
