# Repository list shared by clone_all.sh and update_all.sh.
# Format: "repo_url|local_path|branch"
KXSHIK="https://github.com/pa-kxshik"
AOSPA="https://github.com/AOSPA"

REPOS=(
  # Lahaina platform HALs (vendor/aospa/products/platforms/lahaina.xml)
  "$AOSPA/android_hardware_qcom_audio.git|vendor/qcom/opensource/audio-hal/primary-hal|calcite-888"
  "$AOSPA/android_hardware_qcom_display.git|hardware/qcom/display|calcite-888"
  "$AOSPA/android_hardware_qcom_gps.git|hardware/qcom/gps|calcite-legacy-component"
  "$AOSPA/android_hardware_qcom_media.git|hardware/qcom/media|calcite-888"
  "$KXSHIK/android_hardware_qcom_thermal.git|vendor/qcom/opensource/thermal-hal|calcite-legacy"

  # Xiaomi HALs and NXP NFC HAL
  "$AOSPA/android_hardware_xiaomi.git|hardware/xiaomi|calcite"
  "$AOSPA/android_vendor_nxp_opensource_halimpl.git|vendor/nxp/opensource/halimpl|vauxite-SN100X-legacy"
  "$AOSPA/android_vendor_nxp_opensource_hidlimpl.git|vendor/nxp/opensource/hidlimpl|vauxite-SN100X-legacy"

  # MIUI Camera and Dolby
  "$KXSHIK/proprietary_vendor_xiaomi_camera.git|vendor/xiaomi/camera|calcite"
  "$KXSHIK/proprietary_vendor_sony_dolby.git|vendor/sony/dolby|calcite"
  "$KXSHIK/android_packages_apps_LunarisDolby.git|packages/apps/LunarisDolby|calcite"

  # Device, kernel and vendor
  "$KXSHIK/device_xiaomi_vili.git|device/xiaomi/vili|calcite"
  "$KXSHIK/kernel_xiaomi_vili.git|kernel/xiaomi/vili|calcite"
  "$KXSHIK/vendor_xiaomi_vili.git|vendor/xiaomi/vili|calcite"
)
