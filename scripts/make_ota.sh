#!/bin/bash
# Build a regular A/B OTA zip (without Virtual A/B snapshots and without touching recovery)
# from signed-target_files.zip produced by sign_release.sh, plus LineageOS updater.json.
# Usage (WSL): make_ota.sh <version, e.g. 24.0-20261225> [release_dir] [download_url_base]
set -euo pipefail

VER=${1:?version required}
DST=${2:-"$PWD/release-$VER"}
URLBASE=${3:-"https://github.com/glebn2/lineage_balmuda_phone/releases/download/$VER"}
L="${ANDROID_BUILD_TOP:-$HOME/lineage}"
K="${ANDROID_CERTS:-$HOME/.android-certs}"
HB="$L/out/host/linux-x86/bin"
JDK=$(ls -d "$L/prebuilts/jdk/jdk21/linux-x86" 2>/dev/null || ls -d "$L"/prebuilts/jdk/jdk*/linux-x86 | tail -n 1)
export PATH="$HB:$JDK/bin:$PATH"

TF="$DST/signed-target_files.zip"
[ -s "$TF" ] || { echo "ERROR: missing $TF"; exit 1; }

W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT

# Update only 3 tiny META files in place via Info-ZIP (no full 4 GB re-deflate):
# - drop "recovery" from META/ab_partitions.txt so OTA never overwrites TWRP;
# - strip all virtual_ab* keys and force virtual_ab=false so payload is plain A/B (kernel 4.19 lacks dm-user/VABC).
cp "$TF" "$W/tf.zip"
mkdir -p "$W/META"
unzip -p "$TF" META/ab_partitions.txt | awk '!/^[[:space:]]*recovery[[:space:]]*$/' > "$W/META/ab_partitions.txt"
for f in misc_info.txt dynamic_partitions_info.txt; do
  unzip -p "$TF" "META/$f" | awk '!/^virtual_ab/' > "$W/META/$f"
  echo "virtual_ab=false" >> "$W/META/$f"
done
( cd "$W" && zip -q "$W/tf.zip" META/ab_partitions.txt META/misc_info.txt META/dynamic_partitions_info.txt )

NAME="lineage-$VER-UNOFFICIAL-BALMUDA_Phone-OTA.zip"
cd "$L"
ota_from_target_files -k "$K/releasekey" "$W/tf.zip" "$DST/$NAME"

python3 - "$DST/$NAME" "$TF" "$URLBASE" > "$DST/updater.json" <<'EOF'
import hashlib, json, os, sys, zipfile
ota, tf, base = sys.argv[1:4]
def props(z, name):
    return dict(l.split("=", 1) for l in z.read(name).decode().splitlines() if "=" in l and not l.startswith("#"))
with zipfile.ZipFile(tf) as z:
    s = {}
    for n in ("SYSTEM/build.prop", "PRODUCT/etc/build.prop"):
        s.update(props(z, n))
with zipfile.ZipFile(ota) as z:
    names = z.namelist()
    assert "payload.bin" in names and "payload_properties.txt" in names, "not an A/B OTA package"
    meta = props(z, "META-INF/com/android/metadata")
h = hashlib.sha256()
with open(ota, "rb") as f:
    for b in iter(lambda: f.read(1 << 20), b""):
        h.update(b)
fn = os.path.basename(ota)
sdk_raw = s.get("ro.build.version.sdk", "").strip()
sdk_level = int(sdk_raw) if sdk_raw.isdigit() else None
print(json.dumps([{
    "datetime": int(s["ro.build.date.utc"]),
    "files": [{
        "filename": fn,
        "os_patch_level": s.get("ro.build.version.security_patch", ""),
        "os_sdk_level": sdk_level,
        "ota_property_files": meta.get("ota-property-files", "").strip(),
        "sha256": h.hexdigest(),
        "size": os.path.getsize(ota),
        "url": f"{base}/{fn}",
    }],
    "type": s.get("ro.lineage.releasetype", "UNOFFICIAL"),
    "version": s.get("ro.lineage.build.version", ""),
}], indent=2))
EOF
cat "$DST/updater.json"
( cd "$DST" && sha256sum *.zip > SHA256SUMS.txt && cat SHA256SUMS.txt )
