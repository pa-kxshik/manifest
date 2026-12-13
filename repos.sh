# Repository list shared by clone_all.sh and update_all.sh.
# Format: "repo_url|local_path|branch"
# The kernel branch comes from KERNEL_BRANCH (see choose_kernel_branch below).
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

  # Pentas fork and Google WebView (arm64 + arm)
  "$KXSHIK/android_packages_apps_Pentas.git|packages/apps/Pentas|calcite"
  "$KXSHIK/android_vendor_google_webview.git|vendor/google/webview|calcite"

  # Device, kernel and vendor
  "$KXSHIK/device_xiaomi_vili.git|device/xiaomi/vili|calcite"
  "$KXSHIK/kernel_xiaomi_vili.git|kernel/xiaomi/vili|${KERNEL_BRANCH:-calcite}"
  "$KXSHIK/vendor_xiaomi_vili.git|vendor/xiaomi/vili|calcite"
  "$KXSHIK/vendor_xiaomi_vili-firmware.git|vendor/xiaomi/vili-firmware|calcite"
)

KERNEL_PATH="kernel/xiaomi/vili"

# Kernel branches to choose from: plain kernel, or with BakaSU (KernelSU) root.
KERNEL_BRANCHES=(calcite calcite-su)

# choose_kernel_branch <requested> <default>
# Sets KERNEL_BRANCH: the requested branch if given, otherwise asks on a
# terminal (Enter keeps the default), otherwise uses the default.
choose_kernel_branch() {
  local requested="$1" default="$2" b i choice
  if [[ -n "$requested" ]]; then
    for b in "${KERNEL_BRANCHES[@]}"; do
      if [[ "$b" == "$requested" ]]; then KERNEL_BRANCH="$b"; return 0; fi
    done
    echo "Unknown kernel branch: $requested (choose from: ${KERNEL_BRANCHES[*]})" >&2
    exit 1
  fi
  KERNEL_BRANCH="$default"
  [[ -t 0 ]] || return 0
  echo "Kernel branch:"
  for i in "${!KERNEL_BRANCHES[@]}"; do
    b="${KERNEL_BRANCHES[$i]}"
    printf '  %d) %s%s%s\n' "$((i + 1))" "$b" \
      "$([[ "$b" == calcite-su ]] && echo " (BakaSU root)")" \
      "$([[ "$b" == "$default" ]] && echo " [default]")"
  done
  read -r -p "Choose [1-${#KERNEL_BRANCHES[@]}, Enter = $default]: " choice
  if [[ -n "$choice" ]]; then
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#KERNEL_BRANCHES[@]} )); then
      KERNEL_BRANCH="${KERNEL_BRANCHES[$((choice - 1))]}"
    else
      echo "Invalid choice: $choice" >&2
      exit 1
    fi
  fi
  echo "Using kernel branch: $KERNEL_BRANCH"
}

# sync_kernel_submodules <kernel dir>
# Both kernel branches carry NoMount as a submodule, and calcite-su also
# BakaSU, checked out at the commits the branch pins. They are cloned with full
# history: BakaSU's version code is 30700 + its commit count, and its own
# unshallow check misses submodules. A KernelSU directory left over from
# calcite-su is removed on a branch that doesn't pin it.
sync_kernel_submodules() {
  local dir="$1" sub
  if [[ -f "$dir/.gitmodules" ]]; then
    echo "[SUBMOD] $KERNEL_PATH"
    git -C "$dir" submodule sync --recursive
    git -C "$dir" submodule update --init --recursive
    for sub in $(git -C "$dir" config -f .gitmodules --get-regexp '\.path$' | awk '{print $2}'); do
      if [[ "$(git -C "$dir/$sub" rev-parse --is-shallow-repository 2>/dev/null)" == true ]]; then
        echo "[UNSHALLOW] $KERNEL_PATH/$sub"
        git -C "$dir/$sub" fetch --unshallow
      fi
      echo "[SUBMOD] $KERNEL_PATH/$sub at $(git -C "$dir/$sub" rev-parse --short HEAD)" \
        "($(git -C "$dir/$sub" rev-list --count HEAD) commits)"
    done
  fi
  if [[ -d "$dir/KernelSU" ]] && ! git -C "$dir" config -f .gitmodules submodule.KernelSU.path >/dev/null 2>&1; then
    echo "[CLEAN]  $KERNEL_PATH/KernelSU (not used on this branch)"
    rm -rf "$dir/KernelSU"
  fi
}
