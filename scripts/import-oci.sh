#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '用法: %s <OCI归档.tar> <仓库地址/项目/镜像名:标签>\n' "$0"
}
if [[ "${1:-}" == --help ]]; then
  usage
  exit 0
fi
if (( $# != 2 )); then
  usage >&2
  exit 1
fi

archive="$1"
dest="$2"
tls_verify="${TLS_VERIFY:-true}"
case "$dest" in
  *://*|*@*|*:) usage >&2; exit 1 ;;
  */*:*) ;;
  *) usage >&2; exit 1 ;;
esac
case "$tls_verify" in
  true|false) ;;
  *) echo 'TLS_VERIFY 必须是 true 或 false。' >&2; exit 1 ;;
esac

command -v skopeo >/dev/null || { echo '请先安装 Skopeo。' >&2; exit 1; }
[[ -f "$archive" ]] || { printf '找不到归档: %s\n' "$archive" >&2; exit 1; }

if [[ -f "$archive.sha256" ]]; then
  (
    cd "$(dirname "$archive")"
    checksum="./$(basename "$archive").sha256"
    if command -v sha256sum >/dev/null; then
      sha256sum -c "$checksum"
    else
      shasum -a 256 -c "$checksum"
    fi
  )
fi

skopeo copy --all --format v2s2 --dest-tls-verify="$tls_verify" \
  "oci-archive:$archive" "docker://$dest"
skopeo inspect --raw --tls-verify="$tls_verify" "docker://$dest"
printf '\n推送完成: %s\n' "$dest"
