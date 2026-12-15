#!/usr/bin/env bash
# Download the flashing files from your private pad2-artifacts release and
# verify their sha256 checksums. Read-only for the tablet: this script never
# runs fastboot or writes any partition.
#
# Usage:
#   tools/download-release.sh --repo <owner>/<private-repo> [--tag pad2-artifacts] \
#       [--out DIR] [--run-id RUN_ID]
#
#   --run-id RUN_ID   also download the pad2-kali-build artifact of that run and
#                     decompress rootfs.img.zst into rootfs.img (needs zstd).
set -euo pipefail

REPO="${REPO:-}"
TAG="${TAG:-pad2-artifacts}"
OUT="${OUT:-./pad2-files}"
RUN_ID=""

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --repo|-r) REPO=${2:-}; shift 2 ;;
    --tag) TAG=${2:-}; shift 2 ;;
    --out|-o) OUT=${2:-}; shift 2 ;;
    --run-id) RUN_ID=${2:-}; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 1 ;;
  esac
done

die() { echo "ERROR: $*" >&2; exit 1; }

[ -n "$REPO" ] || die "укажите --repo <owner>/<private-repo> (репозиторий с вашим релизом $TAG)"
command -v gh >/dev/null 2>&1 || die "нужен GitHub CLI (gh)"
command -v sha256sum >/dev/null 2>&1 || die "нужна команда sha256sum"

mkdir -p "$OUT"
echo "== downloading release $TAG from $REPO =="
if ! gh release download "$TAG" --repo "$REPO" --dir "$OUT" --clobber \
  --pattern 'pad2-uefi-shelf-avb.img' \
  --pattern 'sda-gpt-primary-new.img' \
  --pattern 'sda-gpt-backup-new.img' \
  --pattern 'esp-native-dbg.img.xz' \
  --pattern 'esp-layout.json' \
  --pattern 'SHA256SUMS' \
  --pattern 'SHA256SUMS.native'; then
  die "не удалось скачать файлы из релиза $TAG репозитория $REPO (он существует? файлы загружены?)"
fi

# Verify every downloaded file that appears (by basename) in a manifest.
# Build manifests may contain paths like uefi/shelf/candidate/foo.img; release
# assets are stored by basename, hence the basename matching.
verify_manifest() {
  local manifest=$1 hash path name got checked=0
  while read -r hash path; do
    [ -n "${hash:-}" ] || continue
    name=$(basename "$path")
    if [ -f "$OUT/$name" ]; then
      got=$(sha256sum "$OUT/$name" | awk '{print $1}')
      if [ "$got" != "$hash" ]; then
        echo "  [FAIL] $name: sha256 mismatch" >&2
        return 1
      fi
      echo "  [OK]   $name"
      checked=$((checked + 1))
    fi
  done < "$manifest"
  [ "$checked" -gt 0 ] || { echo "ERROR: в $manifest не найдено совпадений для скачанных файлов" >&2; return 1; }
}

echo "== verifying sha256 =="
verify_manifest "$OUT/SHA256SUMS"
verify_manifest "$OUT/SHA256SUMS.native"

if [ -f "$OUT/esp-native-dbg.img.xz" ]; then
  if command -v xz >/dev/null 2>&1; then
    xz -dkf "$OUT/esp-native-dbg.img.xz"
    echo "== decompressed: $OUT/esp-native-dbg.img =="
  else
    echo "WARN: xz не найден — распакуйте вручную: xz -d $OUT/esp-native-dbg.img.xz"
  fi
fi

if [ -n "$RUN_ID" ]; then
  command -v zstd >/dev/null 2>&1 || die "для --run-id нужна команда zstd"
  echo "== downloading build artifact pad2-kali-arm64-$RUN_ID =="
  rm -rf "$OUT/artifact"
  gh run download "$RUN_ID" --repo "$REPO" --name "pad2-kali-arm64-$RUN_ID" --dir "$OUT/artifact"
  zst=$(find "$OUT/artifact" -name 'rootfs.img.zst' -print -quit)
  [ -n "$zst" ] || die "в артефакте pad2-kali-arm64-$RUN_ID не найден rootfs.img.zst"
  zstd -d -f "$zst" -o "$OUT/rootfs.img"
  ls -lh "$OUT/rootfs.img"
fi

echo
echo "Done. Files are in: $OUT"
ls -lh "$OUT" 2>/dev/null || true
echo "Next: verify the sha256 output above and follow docs/FULL.ru.md (or docs/FULL.en.md) for flashing."
