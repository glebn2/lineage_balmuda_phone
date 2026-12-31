#!/bin/bash
# Sign a LineageOS target-files package with release keys (~/.android-certs) and build a TWRP-flashable zip.
# Usage (WSL):
#   sign_release.sh <version, e.g. 24.0-20261225> [output_dir]
# Env overrides:
#   ANDROID_BUILD_TOP  (default: ~/lineage)
#   ANDROID_CERTS      (default: ~/.android-certs)
#   EXPECTED_BUILD_TYPE (default: userdebug; set "any" to skip check)
set -euo pipefail

VER=${1:?version required}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DST=${2:-"$PWD/release-$VER"}
L="${ANDROID_BUILD_TOP:-$HOME/lineage}"
K="${ANDROID_CERTS:-$HOME/.android-certs}"
TWRP_ZIP_PY="${TWRP_ZIP_PY:-$SCRIPT_DIR/../twrp-zip/build_lineage_zip.py}"
OUT="$L/out/target/product/A101BM"
SUBJ='/C=JP/O=LineageOS A101BM unofficial/OU=Release'
HB="$L/out/host/linux-x86/bin"
JDK=$(ls -d "$L/prebuilts/jdk/jdk21/linux-x86" 2>/dev/null || ls -d "$L"/prebuilts/jdk/jdk*/linux-x86 | tail -n 1)
export PATH="$HB:$JDK/bin:$PATH"
cd "$L"

mkdir -p "$K"
chmod 700 "$K"
# make_key always exits 1 via EXIT trap; validate output files explicitly.
mk() {
  echo "" | "$1" "$2" "$3" >/dev/null 2>&1 || true
  [ -s "$2.pk8" ] && [ -s "$2.x509.pem" ] || { echo "make_key failed for $2"; exit 1; }
}
for c in bluetooth cyngn-app media networkstack nfc platform releasekey sdk_sandbox shared testcert verity; do
  [ -e "$K/$c.pk8" ] || mk development/tools/make_key "$K/$c" "$SUBJ/CN=$c"
done
ln -sf releasekey.pk8 "$K/testkey.pk8"
ln -sf releasekey.x509.pem "$K/testkey.x509.pem"
if [ ! -x "$K/make_key4096" ]; then
  sed 's|2048|4096|g' development/tools/make_key > "$K/make_key4096"
  chmod +x "$K/make_key4096"
fi

TF=$(ls -t "$OUT"/obj/PACKAGING/target_files_intermediates/*-target_files*.zip | head -n 1)
BUILD_TYPE=$(unzip -p "$TF" SYSTEM/build.prop | sed -n 's/^ro\.build\.type=//p' | head -n 1)
EXPECTED_TYPE="${EXPECTED_BUILD_TYPE:-userdebug}"
echo "target-files: $TF (ro.build.type=${BUILD_TYPE:-unknown})"
if [ "$EXPECTED_TYPE" != "any" ] && [ "$BUILD_TYPE" != "$EXPECTED_TYPE" ]; then
  echo "ERROR: expected ro.build.type=$EXPECTED_TYPE, got '${BUILD_TYPE:-unknown}' (override with EXPECTED_BUILD_TYPE)"
  exit 1
fi

ARGS=()
# Per-APEX RSA-4096 container + payload keys; skip PRESIGNED.
while IFS= read -r line; do
  name=$(echo "$line" | sed -n 's/^name="\([^"]*\)".*/\1/p')
  [ -n "$name" ] || continue
  echo "$line" | grep -q 'container_certificate="PRESIGNED"' && continue
  apex=${name%.apex}; apex=${apex%.capex}
  if [ ! -e "$K/$apex.pk8" ]; then
    mk "$K/make_key4096" "$K/$apex" "$SUBJ/CN=$apex"
    openssl pkcs8 -in "$K/$apex.pk8" -inform DER -nocrypt -out "$K/$apex.pem"
  fi
  ARGS+=(--extra_apks "$name=$K/$apex" --extra_apex_payload_key "$name=$K/$apex.pem")
done < <(unzip -p "$TF" META/apexkeys.txt)

# Any APK signed with a non-standard cert -> releasekey.
STD='testkey|platform|shared|media|networkstack|bluetooth|nfc|sdk_sandbox|releasekey|PRESIGNED|cyngn-app'
while IFS= read -r line; do
  name=$(echo "$line" | sed -n 's/^name="\([^"]*\)".*/\1/p')
  cert=$(echo "$line" | sed -n 's/.*certificate="\([^"]*\)".*/\1/p')
  [ -n "$name" ] && [ -n "$cert" ] || continue
  base=$(basename "$cert" .x509.pem)
  echo "$base" | grep -qE "^($STD)$" && continue
  ARGS+=(--extra_apks "$name=$K/releasekey")
done < <(unzip -p "$TF" META/apkcerts.txt)

W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT

# Releasetools rebuild boot.img using META/misc_info.txt:mkbootimg_version_args (17/2026-XX),
# overriding BOARD_MKBOOTIMG_ARGS (11.0.0/2023-09 required for TWRP /data decryption).
# Update only META/misc_info.txt in place with Info-ZIP instead of re-deflating the entire 4 GB zip.
cp "$TF" "$W/tf.zip"
mkdir -p "$W/META"
unzip -p "$TF" META/misc_info.txt | awk '!/^mkbootimg_version_args=/' > "$W/META/misc_info.txt"
echo "mkbootimg_version_args=--os_version 11.0.0 --os_patch_level 2023-09" >> "$W/META/misc_info.txt"
( cd "$W" && zip -q "$W/tf.zip" META/misc_info.txt )

sign_target_files_apks -o -d "$K" "${ARGS[@]}" "$W/tf.zip" "$W/signed-target_files.zip"
rm -f "$W/tf.zip"
img_from_target_files "$W/signed-target_files.zip" "$W/signed-img.zip"
mkdir -p "$DST" "$W/img"
unzip -o -q "$W/signed-img.zip" -d "$W/img"

SUFFIX=""

cp "$W/signed-target_files.zip" "$DST/"
python3 "$TWRP_ZIP_PY" \
  "$VER-UNOFFICIAL" "$DST/lineage-$VER-UNOFFICIAL-BALMUDA_Phone${SUFFIX}-TWRP.zip" "$W/img"
( cd "$DST" && sha256sum *.zip > SHA256SUMS.txt && cat SHA256SUMS.txt )
