#!/usr/bin/env bash
# Installs CI tools from their official release downloads, verified against sha256 hashes pinned
# here, without third-party GitHub Actions.
#
# Usage: .github/scripts/install-tools.sh <tool>...   tools: helm, kubeconform, terraform
#
# Versions must match mise.toml (used for local development); the script fails if they drift.
# To bump a tool: change it in mise.toml and here, taking the hashes from the project's published
# checksums (helm: https://get.helm.sh/helm-<version>-linux-<arch>.tar.gz.sha256sum,
# kubeconform: the CHECKSUMS file of the GitHub release, terraform:
# https://releases.hashicorp.com/terraform/<version>/terraform_<version>_SHA256SUMS).
#
# markdownlint-cli2 isn't installed here: CI runs its official image, pinned by digest, in
# ci-docs.yml.
set -euo pipefail

HELM_VERSION=4.3.1
declare -A HELM_SHA256=(
  [amd64]=0403a88ae20913d11b10a2467b50087721fea7581736da6b9d3992f5357fe54b
  [arm64]=8cf8f66ecbc252ac8f7f06cca68aba88508ddfde3a6a34feb1678ad1694b4f88
)

KUBECONFORM_VERSION=0.8.0
declare -A KUBECONFORM_SHA256=(
  [amd64]=9bc2bffbf71f261128533edaf912153948b7ff238f9a531ae6d34466ec287883
  [arm64]=1f53fc8e81258197a35e8603054162a5af1de8c5af13746c71ab680d9534ed87
)

TERRAFORM_VERSION=1.17.3
declare -A TERRAFORM_SHA256=(
  [amd64]=c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510
  [arm64]=f776c79bfd8ab9c2ddef36a2a2c27b8b44f9cd0ab56f7e6ce1e39e5884a985db
)

[[ "$#" -gt 0 ]] || { echo "usage: $0 <tool>..." >&2; exit 2; }
[[ "${RUNNER_OS:-}" == Linux ]] || { echo "only Linux runners are supported" >&2; exit 1; }
case "${RUNNER_ARCH:-}" in
  X64) arch=amd64 ;;
  ARM64) arch=arm64 ;;
  *) echo "unsupported runner architecture: ${RUNNER_ARCH:-unset}" >&2; exit 1 ;;
esac

bin_dir="$RUNNER_TEMP/tools/bin"
work="$(mktemp -d "$RUNNER_TEMP/tools-download.XXXXXX")"
mkdir -p "$bin_dir"

# Fails when the version pinned here isn't the one in mise.toml.
check_mise_pin() {
  local tool=$1 version=$2 pinned
  pinned="$(sed -n "s/^$tool = \"\(.*\)\"$/\1/p" "$GITHUB_WORKSPACE/mise.toml")"
  [[ "$pinned" == "$version" ]] || {
    echo "$tool: install-tools.sh pins $version but mise.toml pins '${pinned}'; update both" >&2
    exit 1
  }
}

# download <url> <sha256> <file>
download() {
  local url=$1 sha256=$2 file=$3
  curl -fsSL --retry 3 -o "$work/$file" "$url"
  echo "$sha256  $work/$file" | sha256sum --check --strict
}

for tool in "$@"; do
  case "$tool" in
    helm)
      check_mise_pin helm "$HELM_VERSION"
      download "https://get.helm.sh/helm-v$HELM_VERSION-linux-$arch.tar.gz" "${HELM_SHA256[$arch]}" helm.tar.gz
      tar -xzf "$work/helm.tar.gz" -C "$work" "linux-$arch/helm"
      install -m 0755 "$work/linux-$arch/helm" "$bin_dir/helm"
      ;;
    kubeconform)
      check_mise_pin kubeconform "$KUBECONFORM_VERSION"
      download "https://github.com/yannh/kubeconform/releases/download/v$KUBECONFORM_VERSION/kubeconform-linux-$arch.tar.gz" \
        "${KUBECONFORM_SHA256[$arch]}" kubeconform.tar.gz
      tar -xzf "$work/kubeconform.tar.gz" -C "$work" kubeconform
      install -m 0755 "$work/kubeconform" "$bin_dir/kubeconform"
      ;;
    terraform)
      check_mise_pin terraform "$TERRAFORM_VERSION"
      download "https://releases.hashicorp.com/terraform/$TERRAFORM_VERSION/terraform_${TERRAFORM_VERSION}_linux_$arch.zip" \
        "${TERRAFORM_SHA256[$arch]}" terraform.zip
      unzip -q "$work/terraform.zip" terraform -d "$work"
      install -m 0755 "$work/terraform" "$bin_dir/terraform"
      ;;
    *)
      echo "unknown tool: $tool" >&2
      exit 2
      ;;
  esac
done

rm -rf "$work"
echo "$bin_dir" >> "$GITHUB_PATH"

for tool in "$@"; do
  case "$tool" in
    helm) echo "helm $("$bin_dir/helm" version --short)" ;;
    kubeconform) echo "kubeconform $("$bin_dir/kubeconform" -v)" ;;
    terraform) "$bin_dir/terraform" version | head -1 ;;
    *)
      echo "unknown tool: $tool" >&2
      exit 2
      ;;
  esac
done
