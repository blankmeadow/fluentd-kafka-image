#!/usr/bin/env bash
set -euo pipefail

tag=v4.2.4-kafka2-upstream
default_archive="fluentd-kafka-${tag}-multiarch-oci.tar"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

if [[ "${1:-}" == --help ]]; then
  printf '用法: %s [输出文件.tar]\n' "$0"
  exit 0
fi
if (( $# > 1 )); then
  printf '用法: %s [输出文件.tar]\n' "$0" >&2
  exit 1
fi

command -v podman >/dev/null || { echo '请先安装 Podman。' >&2; exit 1; }
archive="${1:-$default_archive}"
archive_dir="$(cd "$(dirname "$archive")" && pwd -P)"
archive="$archive_dir/$(basename "$archive")"
if [[ -e "$archive" || -e "$archive.sha256" ]]; then
  printf '输出文件已存在: %s\n' "$archive" >&2
  exit 1
fi

if [[ "$(uname -s)" == Darwin ]]; then
  podman machine ssh true >/dev/null
  run_vm() {
    local remote_cmd
    printf -v remote_cmd '%q ' "$@"
    podman machine ssh "$remote_cmd"
  }
  run_podman() {
    if [[ -n "${PODMAN_VM_PROXY:-}" ]]; then
      run_vm env "HTTP_PROXY=$PODMAN_VM_PROXY" "HTTPS_PROXY=$PODMAN_VM_PROXY" podman "$@"
    else
      run_vm podman "$@"
    fi
  }
else
  run_podman() { podman "$@"; }
fi

tmp_dir="$(mktemp -d "$archive_dir/.fluentd-oci.XXXXXXXX")"
manifest="localhost/fluentd-kafka-export:${tmp_dir##*.}"
vm_tmp_dir=""
cleanup() {
  run_podman manifest rm "$manifest" >/dev/null 2>&1 || true
  if [[ -n "$vm_tmp_dir" ]]; then
    run_vm rm -rf -- "$vm_tmp_dir" || true
  fi
  rm -rf -- "$tmp_dir"
}
trap cleanup EXIT

name="$(basename "$archive")"
run_podman build --platform linux/amd64,linux/arm64 --manifest "$manifest" "$repo_dir"
if [[ "$(uname -s)" == Darwin ]]; then
  vm_tmp_dir="$(run_vm mktemp -d /var/tmp/fluentd-oci.XXXXXXXX)"
  run_podman manifest push --all "$manifest" "oci-archive:$vm_tmp_dir/image.tar:$tag"
  run_vm cat "$vm_tmp_dir/image.tar" > "$tmp_dir/$name"
else
  run_podman manifest push --all "$manifest" "oci-archive:$tmp_dir/$name:$tag"
fi

(
  cd "$tmp_dir"
  if command -v sha256sum >/dev/null; then
    sha256sum "./$name"
  else
    shasum -a 256 "./$name"
  fi
) > "$tmp_dir/$name.sha256"
mv -- "$tmp_dir/$name" "$archive"
mv -- "$tmp_dir/$name.sha256" "$archive.sha256"
printf '归档: %s\n校验文件: %s\n' "$archive" "$archive.sha256"
