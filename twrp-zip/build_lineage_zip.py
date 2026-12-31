#!/usr/bin/env python3
"""Build a TWRP-flashable LineageOS zip for BALMUDA Phone (A101BM / X01A).

Splits images into 128 MiB chunks (<name>.000, .001, ...); writes images.txt
(name kind size sha256 chunks) and install.prop (model, version, super_size).

Usage (WSL):
  python3 build_lineage_zip.py <version> <out.zip> <product_img_dir>
"""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile

CHUNK = 128 * 1024 * 1024
HERE = os.path.dirname(os.path.abspath(__file__))
SUPER_SIZE = 13958643712
MODEL = "BALMUDA_Phone"  # Informational in install.prop; installer checks super_size instead.
# Logical partitions first, then boot/dtbo, vbmeta last.
ITEMS = [
    ("system_b", "logical", "system.img"),
    ("system_ext_b", "logical", "system_ext.img"),
    ("product_b", "logical", "product.img"),
    ("vendor_b", "logical", "vendor.img"),
    ("odm_b", "logical", "odm.img"),
    ("boot_b", "raw", "boot.img"),
    ("dtbo_b", "raw", "dtbo.img"),
    ("vbmeta_system_b", "raw", "vbmeta_system.img"),
    ("vbmeta_b", "raw", "vbmeta.img"),
]


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(f"Usage: {sys.argv[0]} <version> <out.zip> <product_img_dir>")
    version, out, prod = sys.argv[1:4]

    # boot.img must carry os_version 11.0.0 / 2023-09 (uint32 LE @ offset 44) so TWRP can decrypt /data.
    with open(os.path.join(prod, "boot.img"), "rb") as f:
        f.seek(44)
        osv = int.from_bytes(f.read(4), "little")
    assert osv == 0x16000179, f"boot.img os_version 0x{osv:08x}, expected 0x16000179"

    top = os.environ.get("ANDROID_BUILD_TOP") or os.path.expanduser("~/lineage")
    simg2img = os.path.join(top, "out/host/linux-x86/bin/simg2img")
    backuptool_dir = os.path.join(top, "vendor/lineage/prebuilt/common/bin")

    tmpd = tempfile.mkdtemp(prefix="lineage-zip-")
    tmp_zip = out + ".part"
    try:
        def raw_image(path: str) -> str:
            with open(path, "rb") as f:
                magic = int.from_bytes(f.read(4), "little")
            if magic != 0xED26FF3A:
                return path
            raw = os.path.join(tmpd, os.path.basename(path) + ".raw")
            subprocess.run([simg2img, path, raw], check=True)
            return raw

        lines = ["# name kind size sha256 chunks"]
        with zipfile.ZipFile(tmp_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for sub in ("update-binary", "updater-script"):
                src = os.path.join(HERE, "META-INF/com/google/android", sub)
                data = open(src, "rb").read().replace(b"\r\n", b"\n")
                z.writestr("META-INF/com/google/android/" + sub, data)
            for fn in ("backuptool.sh", "backuptool.functions"):
                data = open(os.path.join(backuptool_dir, fn), "rb").read().replace(b"\r\n", b"\n")
                z.writestr(fn, data)
            z.writestr("install.prop", f"model={MODEL}\nversion={version}\nsuper_size={SUPER_SIZE}\n")
            for name, kind, fn in ITEMS:
                path = raw_image(os.path.join(prod, fn))
                size = os.path.getsize(path)
                h = hashlib.sha256()
                n = 0
                with open(path, "rb") as f:
                    while True:
                        data = f.read(CHUNK)
                        if not data:
                            break
                        h.update(data)
                        z.writestr(f"{name}.{n:03d}", data)
                        n += 1
                lines.append(f"{name} {kind} {size} {h.hexdigest()} {n}")
                print(lines[-1], flush=True)
            z.writestr("images.txt", "\n".join(lines) + "\n")
        os.replace(tmp_zip, out)
        print("written", out)
    except BaseException:
        if os.path.exists(tmp_zip):
            os.remove(tmp_zip)
        raise
    finally:
        shutil.rmtree(tmpd, ignore_errors=True)


if __name__ == "__main__":
    main()
