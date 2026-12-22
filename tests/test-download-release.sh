#!/usr/bin/env bash
# Offline smoke test for tools/download-release.sh (uses a fake `gh`, no network).
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/bin" "$T/src" "$T/out"
printf 'shelf\n' > "$T/src/pad2-uefi-shelf-avb.img"
printf 'gpt1\n' > "$T/src/sda-gpt-primary-new.img"
printf 'gpt2\n' > "$T/src/sda-gpt-backup-new.img"
printf '{}\n' > "$T/src/esp-layout.json"
printf 'fake-esp-image\n' | xz -c > "$T/src/esp-native-dbg.img.xz"
printf 'fake-rootfs-image\n' > "$T/src/rootfs.raw"
if command -v zstd >/dev/null 2>&1; then
  zstd -q -f "$T/src/rootfs.raw" -o "$T/src/rootfs.img.zst.full"
else
  cp "$T/src/rootfs.raw" "$T/src/rootfs.img.zst.full"
fi
sz=$(stat -c %s "$T/src/rootfs.img.zst.full")
half=$((sz / 2))
head -c "$half" "$T/src/rootfs.img.zst.full" > "$T/src/rootfs.img.zst.part-00"
tail -c +"$((half + 1))" "$T/src/rootfs.img.zst.full" > "$T/src/rootfs.img.zst.part-01"
printf 'rootfs.img.zst %s bytes, split into 2 parts\n' "$sz" > "$T/src/rootfs.img.zst.parts.txt"
printf '%s  rootfs.img.zst\n' "$(sha256sum "$T/src/rootfs.img.zst.full" | awk '{print $1}')" > "$T/src/rootfs.img.zst.sha256"

sha() { sha256sum "$1" | awk '{print $1}'; }
{
  echo "$(sha "$T/src/pad2-uefi-shelf-avb.img")  uefi/shelf/candidate/pad2-uefi-shelf-avb.img"
  echo "$(sha "$T/src/sda-gpt-primary-new.img")  gpt/sda-gpt-primary-new.img"
  echo "$(sha "$T/src/sda-gpt-backup-new.img")  gpt/sda-gpt-backup-new.img"
  echo "$(sha "$T/src/esp-layout.json")  gpt/esp-layout.json"
} > "$T/src/SHA256SUMS"
{
  echo "$(sha "$T/src/esp-native-dbg.img.xz")  esp-native.img.not-there"
  echo "$(sha "$T/src/esp-native-dbg.img.xz")  esp-native-dbg.img.xz"
} > "$T/src/SHA256SUMS.native"

cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
dir=""
patterns=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dir) dir=$2; shift 2 ;;
    --pattern) patterns+=("$2"); shift 2 ;;
    *) shift ;;
  esac
done
[ -n "$dir" ] || exit 1
mkdir -p "$dir"
for p in "${patterns[@]}"; do
  shopt -s nullglob
  for f in "$FAKE_SRC"/$p; do
    cp "$f" "$dir/"
  done
  shopt -u nullglob
done
EOF
chmod +x "$T/bin/gh"

PATH="$T/bin:$PATH" FAKE_SRC="$T/src" \
  bash "$ROOT_DIR/tools/download-release.sh" --repo test/repo --out "$T/out" > "$T/log.txt"

fail=0
expect() {
  local desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "ok   $desc"
  else
    echo "FAIL $desc"
    fail=1
  fi
}

expect "shelf downloaded" test -s "$T/out/pad2-uefi-shelf-avb.img"
expect "GPT primary downloaded" test -s "$T/out/sda-gpt-primary-new.img"
expect "GPT backup downloaded" test -s "$T/out/sda-gpt-backup-new.img"
expect "layout downloaded" test -s "$T/out/esp-layout.json"
expect "nested manifest basenames verified" grep -Fq '[OK]   pad2-uefi-shelf-avb.img' "$T/log.txt"
expect "native manifest verified" grep -Fq '[OK]   esp-native-dbg.img.xz' "$T/log.txt"
if command -v xz >/dev/null 2>&1; then
  expect "esp-native-dbg.img.xz decompressed" test -s "$T/out/esp-native-dbg.img"
fi
expect "rootfs parts reassembled" test -s "$T/out/rootfs.img.zst"
expect "rootfs sha256 verified" grep -Fq '[OK]   rootfs.img.zst' "$T/log.txt"
if command -v zstd >/dev/null 2>&1; then
  expect "rootfs.img decompressed" test -s "$T/out/rootfs.img"
  expect "rootfs.img content matches" grep -Fq 'fake-rootfs-image' "$T/out/rootfs.img"
else
  expect "reassembled rootfs content matches" grep -Fq 'fake-rootfs-image' "$T/out/rootfs.img.zst"
fi

if [ "$fail" -ne 0 ]; then
  echo "download-release test: FAILED"
  cat "$T/log.txt" >&2
  exit 1
fi
echo "download-release test: OK"
