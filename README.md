# AOSPA Calcite for Xiaomi 11T Pro (vili)

Unified, minimal bring-up: one device tree (no sm8350-common), one vendor tree,
and an inline kernel based on LineageOS/android_kernel_qcom_sm8350.

| Path | Repository |
|---|---|
| device/xiaomi/vili | [pa-kxshik/device_xiaomi_vili](https://github.com/pa-kxshik/device_xiaomi_vili) |
| kernel/xiaomi/vili | [pa-kxshik/kernel_xiaomi_vili](https://github.com/pa-kxshik/kernel_xiaomi_vili) |
| vendor/xiaomi/vili | [pa-kxshik/vendor_xiaomi_vili](https://github.com/pa-kxshik/vendor_xiaomi_vili) |

The lahaina HALs are AOSPA's own branches, as listed in
`vendor/aospa/products/platforms/lahaina.xml`.

## Sync

From the root of an AOSPA calcite tree:

```bash
mkdir -p .repo/local_manifests
curl -o .repo/local_manifests/vili.xml \
    https://raw.githubusercontent.com/pa-kxshik/manifest/calcite/vili.xml
repo sync -c -j$(nproc --all) --force-sync --no-clone-bundle --no-tags
```

Coming from the old pa-vili trees, remove their local manifest first, as well as
the directories it alone provided:

```bash
rm .repo/local_manifests/<old pa-vili manifest>.xml
rm -rf device/xiaomi/sm8350-common device/xiaomi/vili-kernel \
       vendor/xiaomi/sm8350-common kernel/xiaomi/sm8350 \
       hardware/qcom/bootctrl vendor/qcom/opensource/thermal-hal
```

## Build

```bash
./rom-build.sh vili -t userdebug
```

To test only the kernel on top of a ROM that already boots:

```bash
. build/envsetup.sh && lunch aospa_vili-userdebug
m bootimage vendorbootimage dtboimage
fastboot flash boot boot.img
fastboot flash vendor_boot vendor_boot.img
fastboot flash dtbo dtbo.img
```
