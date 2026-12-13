# AOSPA Calcite for Xiaomi 11T Pro (vili)

Unified, minimal bring-up: one device tree (no sm8350-common), one vendor tree,
and an inline kernel based on LineageOS/android_kernel_qcom_sm8350.

| Path | Repository | Branch |
|---|---|---|
| `device/xiaomi/vili` | [pa-kxshik/device_xiaomi_vili](https://github.com/pa-kxshik/device_xiaomi_vili) | `calcite` |
| `kernel/xiaomi/vili` | [pa-kxshik/kernel_xiaomi_vili](https://github.com/pa-kxshik/kernel_xiaomi_vili) | `calcite` |
| `vendor/xiaomi/vili` | [pa-kxshik/vendor_xiaomi_vili](https://github.com/pa-kxshik/vendor_xiaomi_vili) | `calcite` |
| `vendor/qcom/opensource/audio-hal/primary-hal` | AOSPA/android_hardware_qcom_audio | `calcite-888` |
| `hardware/qcom/display` | AOSPA/android_hardware_qcom_display | `calcite-888` |
| `hardware/qcom/gps` | AOSPA/android_hardware_qcom_gps | `calcite-legacy-component` |
| `hardware/qcom/media` | AOSPA/android_hardware_qcom_media | `calcite-888` |
| `vendor/qcom/opensource/thermal-hal` | [pa-kxshik/android_hardware_qcom_thermal](https://github.com/pa-kxshik/android_hardware_qcom_thermal) | `calcite-legacy` |
| `hardware/xiaomi` | AOSPA/android_hardware_xiaomi | `calcite` |
| `vendor/nxp/opensource/halimpl` | AOSPA/android_vendor_nxp_opensource_halimpl | `vauxite-SN100X-legacy` |
| `vendor/nxp/opensource/hidlimpl` | AOSPA/android_vendor_nxp_opensource_hidlimpl | `vauxite-SN100X-legacy` |
| `vendor/xiaomi/camera` | [pa-kxshik/proprietary_vendor_xiaomi_camera](https://github.com/pa-kxshik/proprietary_vendor_xiaomi_camera) | `calcite` |
| `vendor/sony/dolby` | [pa-kxshik/proprietary_vendor_sony_dolby](https://github.com/pa-kxshik/proprietary_vendor_sony_dolby) | `calcite` |
| `packages/apps/LunarisDolby` | [pa-kxshik/android_packages_apps_LunarisDolby](https://github.com/pa-kxshik/android_packages_apps_LunarisDolby) | `calcite` |
| `packages/apps/Pentas` | [pa-kxshik/android_packages_apps_Pentas](https://github.com/pa-kxshik/android_packages_apps_Pentas) | `calcite` |
| `vendor/google/webview` | [pa-kxshik/android_vendor_google_webview](https://github.com/pa-kxshik/android_vendor_google_webview) | `calcite` |

The Qualcomm HAL branches are AOSPA's own, as listed in
`vendor/aospa/products/platforms/lahaina.xml`.

---

## Coming from the old pa-vili trees

Remove their local manifest (if you used one) and the directories they alone
provided:

```bash
rm -f .repo/local_manifests/<old pa-vili manifest>.xml
rm -rf device/xiaomi/sm8350-common device/xiaomi/vili-kernel \
       vendor/xiaomi/sm8350-common vendor/xiaomi/camera kernel/xiaomi/sm8350 \
       hardware/xiaomi hardware/qcom/bootctrl vendor/qcom/qrd \
       vendor/sony/dolby packages/apps/LunarisDolby
```

`hardware/qcom/bootctrl` comes back from AOSPA's own manifest on the next
`repo sync`; `hardware/xiaomi`, `vendor/xiaomi/camera`, `vendor/sony/dolby` and
`packages/apps/LunarisDolby` come back from this manifest.

`vendor/xiaomi/camera/vendorsetup.sh` applies two `frameworks/base` patches for
MIUI Camera on every `. build/envsetup.sh`; `repo sync` drops them and the next
envsetup puts them back.

---

## Method 1: Local manifest (recommended)

From the root of an AOSPA calcite tree:

```bash
mkdir -p .repo/local_manifests
curl -o .repo/local_manifests/vili.xml \
    https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/vili.xml
repo sync -c -j$(nproc --all) --force-sync --no-clone-bundle --no-tags
```

---

## Method 2: Helper scripts (`clone_all.sh` & `update_all.sh`)

From the root of an AOSPA calcite tree. The repository list for both scripts
is in `repos.sh`.

```bash
# Clone everything (asks whether to remove existing directories first)
bash <(curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/clone_all.sh)

# Or non-interactively: --clean/--remove or --no-clean, and --full for full history
curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/clone_all.sh | bash -s -- --clean

# Update everything later (discards local changes in these repos)
bash <(curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/update_all.sh)

# Pick the kernel without the menu: calcite, or calcite-su (BakaSU root)
curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/clone_all.sh | bash -s -- --no-clean -k calcite-su
curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/update_all.sh | bash -s -- -k calcite
```

Kernel branch: both scripts ask which kernel to use, `calcite` or
`calcite-su` (with BakaSU root), or take it from `-k`/`--kernel`. Without a
terminal (piped to `bash -s`) and without `-k`, `clone_all.sh` uses `calcite`
and `update_all.sh` keeps the branch the kernel is already on. On `calcite-su`
the BakaSU submodule is checked out, with full history (its version code is
counted from its commits), at the commit the kernel branch pins; it moves when
that pin is updated in the kernel repo. After switching branches, remove
`out/target/product/vili/obj/KERNEL_OBJ` before building.

Or download and run them locally:

```bash
for f in repos.sh clone_all.sh update_all.sh; do
    curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/$f -o $f
done
chmod +x clone_all.sh update_all.sh
./clone_all.sh                 # or ./clone_all.sh -k calcite-su
./update_all.sh                # or ./update_all.sh -k calcite
```

Note: `repo sync` resets AOSPA's own `vendor/qcom/opensource/thermal-hal`
checkout. Run `./update_all.sh` after every `repo sync`, or use Method 1.

---

## Building

```bash
. build/envsetup.sh
lunch aospa_vili-userdebug
m bacon
```

To test only the kernel on top of a ROM that already boots:

```bash
m bootimage vendorbootimage dtboimage
fastboot flash boot out/target/product/vili/boot.img
fastboot flash vendor_boot out/target/product/vili/vendor_boot.img
fastboot flash dtbo out/target/product/vili/dtbo.img
fastboot reboot
```

---

## Standalone kernel (AnyKernel3 zip)

`build_vili_kernel.sh` builds the kernel outside the ROM tree and packages it
as a flashable AnyKernel3 zip. It clones everything it needs (kernel with
submodules, clang r563880c, AnyKernel3) into `./vili-kernel-work`, asks which
kernel branch to build, and writes the zip to `vili-kernel-work/dist/`.

```bash
sudo apt install git make bc bison flex python3 zip curl tar perl cpio rsync libssl-dev libelf-dev
./build_vili_kernel.sh                 # pick a branch from the menu
./build_vili_kernel.sh -b calcite-su   # or name it
./build_vili_kernel.sh -p              # repackage the last build only
```

Set `CLANG_DIR` to an existing `clang-r563880c` (for example the one in an
AOSPA tree's `prebuilts/clang/host/linux-x86`) to skip the clang download.
See `./build_vili_kernel.sh --help` for all options.

Flash the zip from recovery only. It replaces boot (kernel only, the ramdisk is
kept), the dtb and `msm_drm.ko` in vendor_boot, dtbo, and the modules in
`/vendor/lib/modules`. Back up those partitions first.
