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
  "$AOSPA/android_hardware_qcom_thermal.git|vendor/qcom/opensource/thermal-hal|calcite-legacy"

  # Device, kernel and vendor
  "$KXSHIK/device_xiaomi_vili.git|device/xiaomi/vili|calcite"
  "$KXSHIK/kernel_xiaomi_vili.git|kernel/xiaomi/vili|calcite"
  "$KXSHIK/vendor_xiaomi_vili.git|vendor/xiaomi/vili|calcite"
)
