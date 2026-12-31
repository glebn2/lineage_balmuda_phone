# LineageOS 24.0 for BALMUDA Phone (unofficial)

**English** | [Русский](#русский)

Unofficial LineageOS 24.0 (Android 17) for BALMUDA Phone. One image for A101BM and X01A; the device
codename is `A101BM`.

Builds, TWRP and discussion (Russian): [4PDA thread](https://4pda.to/forum/index.php?showtopic=1068017),
[downloads](https://4pda.to/forum/index.php?showtopic=1068017&view=findpost&p=145680258).

## Install

Downloads: [Releases](https://github.com/glebn2/lineage_balmuda_phone/releases). Take the
`…-TWRP.zip`; the `…-OTA.zip` is for the built-in Updater only and cannot be installed from TWRP.
TWRP image: [twrp_device_balmuda_A101BM releases](https://github.com/glebn2/twrp_device_balmuda_A101BM/releases).

1. Unlock the bootloader. One-button tool: [balmunlock](https://github.com/glebn2/balmunlock).
2. Flash TWRP to both recovery partitions, so it stays available whichever slot is active
   (updates switch slots):

   ```bash
   fastboot flash recovery_a TWRP-3.7.1_12-BALMUDA_Phone-<date>.img
   fastboot flash recovery_b TWRP-3.7.1_12-BALMUDA_Phone-<date>.img
   fastboot reboot recovery
   ```

3. In TWRP: Install → the `…-TWRP.zip`. It writes the active slot; the other slot keeps stock
   until the first update.
4. **Optional Google apps.** Before starting Android, install the MindTheGapps 17 arm64 ZIP.
   With [TWRP 20261213](https://github.com/glebn2/twrp_device_balmuda_A101BM/releases/tag/twrp-3.7.1-20261213)
   or later, choose the next step based on the Android kernel.
   - **LineageOS 24.0-20261129 or another kernel without EROFS:** open **Advanced → GApps compatibility fix** and swipe to confirm.
   - **LineageOS 24.0-20261213 and newer (native EROFS / GMS APEX):** skip the fix.
5. **First install over stock erases data.** If the ROM ZIP was on internal storage, choose
   Wipe → Format Data after installing the ZIPs, then type `yes`. A ROM installed from
   ADB sideload or USB OTG formats data automatically.
6. Reboot → System. The October TWRP still converts GApps automatically on this path.
   For native GMS APEX on that older recovery, use `adb reboot` or update TWRP first.

Updates: Settings → System → System updates (A/B, installs into the other slot, data kept, TWRP stays).
A newer `…-TWRP.zip` can also be installed from TWRP over LineageOS; data is kept.

OTA updates preserve GApps and Magisk from 24.0-test6 onward, including previously
extracted Play services. Leave working GApps in place. Reinstalling MindTheGapps over
an extracted installation can leave both the APK and the APEX on the phone. If you
skipped the fix on a kernel without EROFS, run it in Advanced before trying a reinstall.

## Repositories

| Path | Repository |
|---|---|
| `device/balmuda/A101BM` | [android_device_balmuda_A101BM](https://github.com/glebn2/android_device_balmuda_A101BM) |
| `vendor/balmuda` | [proprietary_vendor_balmuda](https://github.com/glebn2/proprietary_vendor_balmuda) |
| Kernel source (`4.19.325`) | [android_kernel_balmuda_sm7250](https://github.com/glebn2/android_kernel_balmuda_sm7250) (`lineage-24.0`, optional KernelSU-Next: `lineage-24.0-ksu`) |
| `kernel/balmuda/A101BM` | [LineageOS/android_kernel_motorola_sm7250](https://github.com/LineageOS/android_kernel_motorola_sm7250), UAPI headers only |

This repository has the local manifest, build and signing scripts, and the TWRP installer.
TWRP for BALMUDA Phone: [twrp_device_balmuda_A101BM](https://github.com/glebn2/twrp_device_balmuda_A101BM).

## Build

Set up the build environment as described in the LineageOS wiki, then:

```bash
git clone https://github.com/glebn2/lineage_balmuda_phone ~/lineage_balmuda_phone
mkdir -p ~/lineage && cd ~/lineage
repo init -u https://github.com/LineageOS/android.git -b lineage-24.0 --git-lfs --no-clone-bundle
mkdir -p .repo/local_manifests
cp ~/lineage_balmuda_phone/local_manifests/balmuda_phone.xml .repo/local_manifests/
repo sync -c --no-tags
~/lineage_balmuda_phone/scripts/build.sh
```

`build.sh` applies `device/balmuda/A101BM/patches` first. Revert them before `repo sync`:

```bash
device/balmuda/A101BM/patches/apply-patches.sh --revert
```

TWRP zip from a test-key build:

```bash
ANDROID_BUILD_TOP=~/lineage python3 ~/lineage_balmuda_phone/twrp-zip/build_lineage_zip.py \
  24.0-$(date +%Y%m%d)-UNOFFICIAL lineage-BALMUDA_Phone-TWRP.zip ~/lineage/out/target/product/A101BM
```

Signed release:

```bash
~/lineage_balmuda_phone/scripts/build.sh target-files-package otatools
~/lineage_balmuda_phone/scripts/sign_release.sh 24.0-$(date +%Y%m%d) ~/lineage-release
```

## Notes

- Custom-built Linux `4.19.325-balmuda` kernel ([android_kernel_balmuda_sm7250](https://github.com/glebn2/android_kernel_balmuda_sm7250)):
  Clang ThinLTO (`ARMv8.2-A + rcpc`), Shadow Call Stack, ADPF `uclamp`, EROFS, exFAT (UTF-8),
  `BINDER_FREEZER` with `freeze_notification`, `RCU_LAZY`, `LZ4_FAST_DEC_LOOP` + anon workingset
  refault, `UFFDIO_MODE_MMAP_TRYLOCK`, `sys_futex_waitv`, TCP `BBR + fq`, `Smart LPD`, rebuilt
  Kyocera tri-LED driver with `BALMUDA Stock` fade, and 4-level ILITEK glove mode.
  Optional root is provided as a separate `AnyKernel3-ksu-…zip` release asset (KernelSU-Next,
  branch [`lineage-24.0-ksu`](https://github.com/glebn2/android_kernel_balmuda_sm7250/tree/lineage-24.0-ksu));
  the main ROM remains clean and unrooted.
- The boot image keeps the stock header version (11.0.0 / 2023-09) so TWRP can decrypt `/data`.
- SELinux is enforcing; vbmeta verification is disabled.
- Turnip (Mesa 26.1, Vulkan 1.3 for Adreno 620) ships as a prebuilt updatable graphics driver, used only
  for the apps picked in Developer options → Graphics Driver Preferences. Build without it:
  `BALMUDA_ENABLE_TURNIP=false`.
- The vendor QC2 video codec library is binary-patched to report out-of-resources errors correctly, so
  Android can reclaim a hardware decoder from a background app.

## License

Apache-2.0. `gps/` in the device tree keeps its own license headers. Proprietary files belong to
their respective owners.

---

## Русский

Неофициальная LineageOS 24.0 (Android 17) для BALMUDA Phone. Один образ для A101BM и X01A,
кодовое имя устройства — `A101BM`.

Сборки, TWRP и обсуждение: [тема на 4PDA](https://4pda.to/forum/index.php?showtopic=1068017),
[загрузки](https://4pda.to/forum/index.php?showtopic=1068017&view=findpost&p=145680258).

### Установка

Загрузки: [Releases](https://github.com/glebn2/lineage_balmuda_phone/releases). Нужен
`…-TWRP.zip`; `…-OTA.zip` — только для встроенного обновления, из TWRP он не ставится.
Образ TWRP: [релизы twrp_device_balmuda_A101BM](https://github.com/glebn2/twrp_device_balmuda_A101BM/releases).

1. Разблокировать загрузчик. Утилита разблокировки в одну кнопку: [balmunlock](https://github.com/glebn2/balmunlock).
2. Прошить TWRP в оба раздела recovery, чтобы он оставался доступен при любом активном слоте
   (обновления переключают слоты):

   ```bash
   fastboot flash recovery_a TWRP-3.7.1_12-BALMUDA_Phone-<дата>.img
   fastboot flash recovery_b TWRP-3.7.1_12-BALMUDA_Phone-<дата>.img
   fastboot reboot recovery
   ```

3. В TWRP: Install → `…-TWRP.zip`. Пишется активный слот, второй остаётся стоковым до первого
   обновления.
4. **Если нужны сервисы Google**, до запуска Android установите ZIP MindTheGapps 17 arm64.
   В [TWRP от 13 декабря 2026 года](https://github.com/glebn2/twrp_device_balmuda_A101BM/releases/tag/twrp-3.7.1-20261213)
   и новее следующий шаг зависит от ядра Android.
   - **LineageOS 24.0-20261129 и другие ядра без EROFS.** Откройте **Дополнительно → Совместимость GApps**
     (Advanced → GApps compatibility fix) и подтвердите действие свайпом.
   - **LineageOS 24.0-20261213 и новее (нативный EROFS / GMS APEX).** Пропустите этот шаг.
5. **Первая установка поверх стока стирает данные.** Если ZIP прошивки во внутренней
   памяти, после установки всех ZIP выберите Wipe → Format Data и введите `yes`.
   При установке прошивки через ADB sideload или USB OTG установщик форматирует данные сам.
6. Reboot → System. Октябрьский TWRP при таком выходе автоматически распаковывает GApps.
   Чтобы сохранить нативный GMS APEX, в старом recovery используйте `adb reboot` или сначала обновите TWRP.

Обновления: Настройки → Система → Обновления системы (A/B, ставятся во второй слот, данные и TWRP
сохраняются). Новый `…-TWRP.zip` тоже можно поставить из TWRP поверх LineageOS без потери данных.

Начиная с 24.0-test6 при OTA сохраняются GApps и Magisk, включая уже распакованные
сервисы Google. Если всё работает, оставьте их как есть. Повторная установка MindTheGapps
поверх распакованных сервисов может оставить одновременно APK и APEX. Если на ядре без
EROFS пропустили шаг совместимости, сначала выполните его в меню «Дополнительно».

### Репозитории

| Путь | Репозиторий |
|---|---|
| `device/balmuda/A101BM` | [android_device_balmuda_A101BM](https://github.com/glebn2/android_device_balmuda_A101BM) |
| `vendor/balmuda` | [proprietary_vendor_balmuda](https://github.com/glebn2/proprietary_vendor_balmuda) |
| Исходники ядра (`4.19.325`) | [android_kernel_balmuda_sm7250](https://github.com/glebn2/android_kernel_balmuda_sm7250) (`lineage-24.0`, опциональный KernelSU-Next: `lineage-24.0-ksu`) |
| `kernel/balmuda/A101BM` | [LineageOS/android_kernel_motorola_sm7250](https://github.com/LineageOS/android_kernel_motorola_sm7250), только заголовки UAPI |

В этом репозитории — локальный манифест, скрипты сборки и подписи, установщик для TWRP.
TWRP для BALMUDA Phone: [twrp_device_balmuda_A101BM](https://github.com/glebn2/twrp_device_balmuda_A101BM).

### Сборка

Подготовить окружение по вики LineageOS, затем выполнить команды из раздела [Build](#build).
`build.sh` сначала применяет `device/balmuda/A101BM/patches`; перед `repo sync` их нужно откатить
(`device/balmuda/A101BM/patches/apply-patches.sh --revert`).

### Примечания

- Собственное ядро Linux `4.19.325-balmuda` ([android_kernel_balmuda_sm7250](https://github.com/glebn2/android_kernel_balmuda_sm7250)):
  Clang ThinLTO (`ARMv8.2-A + rcpc`), Shadow Call Stack, ADPF `uclamp`, EROFS, exFAT (UTF-8),
  `BINDER_FREEZER` с `freeze_notification`, `RCU_LAZY`, `LZ4_FAST_DEC_LOOP` + защита активных
  страниц ZRAM, `UFFDIO_MODE_MMAP_TRYLOCK`, `sys_futex_waitv`, TCP `BBR + fq`, `Smart LPD`,
  переписанный драйвер RGB-светодиода с профилем `BALMUDA Stock` и 4-уровневый режим перчаток ILITEK.
  Опциональный root (KernelSU-Next, ветка [`lineage-24.0-ksu`](https://github.com/glebn2/android_kernel_balmuda_sm7250/tree/lineage-24.0-ksu))
  публикуется отдельным архивом `AnyKernel3-ksu-…zip` в релизах; основная прошивка остаётся чистой (без root).
- В заголовке boot-образа сохранена стоковая версия (11.0.0 / 2023-09), чтобы TWRP расшифровывал `/data`.
- SELinux в режиме enforcing, проверка vbmeta отключена.
- Turnip (Mesa 26.1, Vulkan 1.3 для Adreno 620) входит в сборку готовым обновляемым графическим драйвером и
  используется только для приложений, выбранных в «Параметрах разработчика → Настройки графического
  драйвера». Сборка без него: `BALMUDA_ENABLE_TURNIP=false`.
- Вендорная библиотека видеокодеков QC2 пропатчена в двоичном виде: она правильно сообщает о нехватке
  ресурсов, и Android может забрать аппаратный декодер у фонового приложения.

### Лицензия

Apache-2.0. `gps/` в дереве устройства сохраняет собственные заголовки лицензий. Проприетарные файлы
принадлежат их правообладателям.
