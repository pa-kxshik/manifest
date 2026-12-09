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
| `vendor/qcom/opensource/thermal-hal` | AOSPA/android_hardware_qcom_thermal | `calcite-legacy` |

The HAL branches are AOSPA's own, as listed in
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
`repo sync`.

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
```

Or download and run them locally:

```bash
for f in repos.sh clone_all.sh update_all.sh; do
    curl -fsSL https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/$f -o $f
done
chmod +x clone_all.sh update_all.sh
./clone_all.sh
./update_all.sh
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
