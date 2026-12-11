#!/usr/bin/env bash
#
# Standalone kernel build for the Xiaomi 11T Pro (vili), packaged as an
# AnyKernel3 zip. Clones everything it needs: the kernel source (with
# submodules: NoMount, and BakaSU on the -su branches), AOSP clang and
# AnyKernel3.
#
# Usage: ./build_vili_kernel.sh [options]
#   Without -b it lists the kernel repo's branches and asks which to build.
#   -b, --branch BRANCH  kernel branch (skips the branch menu)
#   -w, --work DIR       work directory (default: ./vili-kernel-work)
#   -c, --clean          wipe the kernel out/ directory first
#   -n, --no-sync        don't fetch: build the sources already in DIR
#   -p, --package-only   skip clone and build; repackage the last build
#   -h, --help
#
# Environment overrides:
#   KERNEL_REPO  (default https://github.com/pa-kxshik/kernel_xiaomi_vili.git)
#   AK3_REPO     (default https://github.com/Never-Alive/anykernel3.git)
#   AK3_BRANCH   (default AK3)
#   CLANG_DIR    an existing clang-r563880c (e.g. an AOSPA tree's
#                prebuilts/clang/host/linux-x86/clang-r563880c); skips the
#                ~1.5 GB download
#   KERNEL_NAME  zip / kernel.string name (default calcite)
#
# The zip flashes, in recovery only:
#   boot        Image (the boot ramdisk, and any root in it, is kept)
#   vendor_boot dtb (all lahaina dtbs concatenated) + lib/modules/msm_drm.ko
#   dtbo        dtbo.img built from every .dtbo
#   vendor      the kernel's modules, replacing those in /vendor/lib/modules
#               (only modules already present there; /vendor must be
#               writable ext4 without verity, as on AOSPA vili builds)

set -euo pipefail

BRANCH=
DEFAULT_BRANCH=calcite
WORK=$PWD/vili-kernel-work
CLEAN=0
SYNC=1
PKG_ONLY=0

KERNEL_REPO=${KERNEL_REPO:-https://github.com/pa-kxshik/kernel_xiaomi_vili.git}
AK3_REPO=${AK3_REPO:-https://github.com/Never-Alive/anykernel3.git}
AK3_BRANCH=${AK3_BRANCH:-AK3}
CLANG_VER=r563880c
CLANG_URL=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/android16-qpr2-release/clang-$CLANG_VER.tar.gz
KERNEL_NAME=${KERNEL_NAME:-calcite}

die() { echo "error: $*" >&2; exit 1; }
msg() { echo -e "\e[1;32m==>\e[0m $*"; }

while [ $# -gt 0 ]; do
    case $1 in
        -b|--branch) BRANCH=$2; shift ;;
        -w|--work) WORK=$(realpath -m "$2"); shift ;;
        -c|--clean) CLEAN=1 ;;
        -n|--no-sync) SYNC=0 ;;
        -p|--package-only) PKG_ONLY=1; SYNC=0 ;;
        -h|--help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
        *) die "unknown option $1 (see --help)" ;;
    esac
    shift
done

KDIR=$WORK/kernel
OUT=$KDIR/out
AK3=$WORK/anykernel3
STAGE=$WORK/stage
DIST=$WORK/dist

# ---------------------------------------------------------------- host tools
missing=()
for t in git make bc bison flex python3 zip curl tar perl cpio rsync; do
    command -v $t >/dev/null || missing+=($t)
done
[ ${#missing[@]} -eq 0 ] || die "missing host tools: ${missing[*]}
  Debian/Ubuntu: sudo apt install git make bc bison flex python3 zip curl tar perl cpio rsync libssl-dev libelf-dev"
mkdir -p "$WORK" "$DIST"

# --------------------------------------------------------------------- clang
if [ -z "${CLANG_DIR:-}" ]; then
    CLANG_DIR=$WORK/clang-$CLANG_VER
    if [ ! -x "$CLANG_DIR/bin/clang" ]; then
        msg "Downloading clang $CLANG_VER (about 1.5 GB)"
        rm -rf "$CLANG_DIR.tmp" && mkdir -p "$CLANG_DIR.tmp"
        curl -fL --retry 3 "$CLANG_URL" | tar -xz -C "$CLANG_DIR.tmp"
        mv "$CLANG_DIR.tmp" "$CLANG_DIR"
    fi
fi
[ -x "$CLANG_DIR/bin/clang" ] || die "no clang at $CLANG_DIR/bin/clang"
export PATH=$CLANG_DIR/bin:$PATH
msg "Using $(clang --version | head -1)"

# -------------------------------------------------------------------- branch
if [ $PKG_ONLY = 0 ] && [ -z "$BRANCH" ]; then
    mapfile -t branches < <(git ls-remote --heads "$KERNEL_REPO" | sed 's|.*refs/heads/||' | sort)
    [ ${#branches[@]} -gt 0 ] || die "could not list branches of $KERNEL_REPO"
    if [ -t 0 ]; then
        echo "Kernel branches in $KERNEL_REPO:"
        for i in "${!branches[@]}"; do
            mark=; [ "${branches[$i]}" = "$DEFAULT_BRANCH" ] && mark=" (default)"
            printf '  %2d) %s%s\n' $((i + 1)) "${branches[$i]}" "$mark"
        done
        while :; do
            read -rp "Branch to build [number or name, Enter = $DEFAULT_BRANCH]: " ans
            if [ -z "$ans" ]; then
                BRANCH=$DEFAULT_BRANCH
            elif [[ $ans =~ ^[0-9]+$ ]] && [ "$ans" -ge 1 ] && [ "$ans" -le ${#branches[@]} ]; then
                BRANCH=${branches[$((ans - 1))]}
            elif printf '%s\n' "${branches[@]}" | grep -qxF -- "$ans"; then
                BRANCH=$ans
            else
                echo "No such branch: $ans"; continue
            fi
            break
        done
    else
        BRANCH=$DEFAULT_BRANCH
        msg "Not interactive, building $BRANCH"
    fi
fi

# ------------------------------------------------------------- kernel source
# Submodules (NoMount, and BakaSU on the -su branches) at the commits the
# branch pins, with full history: BakaSU's version code is 30700 + its commit
# count, and its own unshallow check misses submodules. A KernelSU dir left
# over from an -su branch is removed on branches that don't pin it.
sync_submodules() {
    local sub
    if [ -f "$KDIR/.gitmodules" ]; then
        git -C "$KDIR" submodule sync --recursive
        git -C "$KDIR" submodule update --init --recursive
        for sub in $(git -C "$KDIR" config -f .gitmodules --get-regexp '\.path$' | awk '{print $2}'); do
            if [ "$(git -C "$KDIR/$sub" rev-parse --is-shallow-repository)" = true ]; then
                git -C "$KDIR/$sub" fetch --unshallow
            fi
            msg "$sub at $(git -C "$KDIR/$sub" rev-parse --short HEAD) ($(git -C "$KDIR/$sub" rev-list --count HEAD) commits)"
        done
    fi
    if [ -d "$KDIR/KernelSU" ] &&
       ! git -C "$KDIR" config -f .gitmodules submodule.KernelSU.path >/dev/null 2>&1; then
        rm -rf "$KDIR/KernelSU"
    fi
}

if [ $PKG_ONLY = 1 ]; then
    [ -f "$OUT/arch/arm64/boot/Image" ] || die "--package-only: no build in $OUT"
elif [ ! -d "$KDIR/.git" ]; then
    msg "Cloning $KERNEL_REPO ($BRANCH)"
    git clone --depth 1 --branch "$BRANCH" "$KERNEL_REPO" "$KDIR"
    sync_submodules
elif [ $SYNC = 1 ]; then
    msg "Updating kernel source to origin/$BRANCH"
    git -C "$KDIR" fetch --depth 1 origin "$BRANCH"
    git -C "$KDIR" checkout -q -B "$BRANCH" FETCH_HEAD
    sync_submodules
fi

# ---------------------------------------------------------------- AnyKernel3
if [ ! -d "$AK3/.git" ]; then
    msg "Cloning AnyKernel3 ($AK3_BRANCH)"
    git clone --depth 1 --branch "$AK3_BRANCH" "$AK3_REPO" "$AK3"
elif [ $SYNC = 1 ]; then
    git -C "$AK3" fetch --depth 1 origin "$AK3_BRANCH"
    git -C "$AK3" checkout -q -B "$AK3_BRANCH" FETCH_HEAD
fi

# --------------------------------------------------------------------- build
# KernelSU (BakaSU) branches get "-bksu" in the kernel release, so uname -r,
# the AnyKernel3 string and the zip name show it.
LOCALVER=
case $BRANCH in *-su) LOCALVER=-bksu ;; esac

MAKE=(make -C "$KDIR" O="$OUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION="$LOCALVER"
      CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
      -j"$(nproc --all)")

if [ $PKG_ONLY = 0 ]; then
    [ $CLEAN = 1 ] && { msg "Cleaning out/"; rm -rf "$OUT"; }
    msg "Configuring (vendor/lahaina-qgki_defconfig + vendor/vili.config)"
    "${MAKE[@]}" vendor/lahaina-qgki_defconfig vendor/vili.config

    # Full UAPI headers (asm/ included) in out/usr/include before the build.
    # KernelSU/BakaSU compiles its preinit runner against them and otherwise
    # runs headers_install itself from several parallel sub-makes at once,
    # which races; this tree's headers_install also drops asm/ for the ROM
    # build, which the runner needs. The ROM build is unaffected.
    msg "Installing UAPI headers"
    "${MAKE[@]}" headers
    if [ -d "$OUT/usr/.staging/include" ]; then
        rsync -mrl --include='*/' --include='*.h' --exclude='*' \
            "$OUT/usr/.staging/include/" "$OUT/usr/include/"
    else
        "${MAKE[@]}" headers_install
    fi
    [ -f "$OUT/usr/include/asm/types.h" ] || die "UAPI headers incomplete (no asm/types.h)"
    msg "Building $BRANCH${LOCALVER:+ ($LOCALVER)}: Image, dtbs and modules"
    "${MAKE[@]}" Image dtbs modules
fi

KREL=$(cat "$OUT/include/config/kernel.release")
msg "Built $KREL"

# --------------------------------------------------------------------- stage
rm -rf "$STAGE" && mkdir -p "$STAGE/vendor_modules" "$STAGE/vboot_modules"
cp "$OUT/arch/arm64/boot/Image" "$STAGE/Image"

DTS=$OUT/arch/arm64/boot/dts/vendor/qcom
ls "$DTS"/*.dtb >/dev/null 2>&1 || die "no dtbs in $DTS"
cat $(ls "$DTS"/*.dtb | sort) > "$STAGE/vendor_dtb"
mapfile -t dtbos < <(find "$OUT/arch/arm64/boot/dts/" -name '*.dtbo' | sort)
[ ${#dtbos[@]} -gt 0 ] || die "no dtbos built"
python3 "$KDIR/scripts/mkdtboimg.py" create "$STAGE/dtbo.img" --page_size=4096 "${dtbos[@]}"
msg "dtb: $(ls "$DTS"/*.dtb | wc -l) dtbs, dtbo.img: ${#dtbos[@]} overlays"

while IFS= read -r ko; do
    name=$(basename "$ko")
    if [ "$name" = msm_drm.ko ]; then
        dst=$STAGE/vboot_modules/$name
    else
        dst=$STAGE/vendor_modules/$name
    fi
    [ -e "$dst" ] && die "two modules named $name"
    llvm-strip --strip-debug -o "$dst" "$ko"
done < <(find "$OUT/" -name '*.ko' -not -path '*/source/*')
[ -f "$STAGE/vboot_modules/msm_drm.ko" ] || die "msm_drm.ko was not built"
msg "Modules: $(ls "$STAGE/vendor_modules" | wc -l) for /vendor, msm_drm.ko for vendor_boot"

# ---------------------------------------------------------------- AK3 package
PKG=$WORK/ak3-pkg
rm -rf "$PKG"
cp -r "$AK3" "$PKG"
rm -rf "$PKG/.git" "$PKG/.gitignore" "$PKG/FUNDING.yml" "$PKG/Makefile" "$PKG/README.md" \
    "$PKG/zipsigner-3.0-dexed.jar" "$PKG/banner"
rm -f "$PKG/modules/system/lib/modules/placeholder"
cp -r "$STAGE"/* "$PKG/"

cat > "$PKG/anykernel.sh" <<EOF
### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=$KERNEL_NAME $KREL for vili
kernel.revision=5.4
kernel.compiler=$(clang --version | head -1 | sed 's/ (http[^)]*)//g')
kernel.made=kxshik
anykernel3.made=osm0sis @ xda-developers
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=vili
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties
EOF

cat >> "$PKG/anykernel.sh" <<'EOF'
### AnyKernel install
# vendor_boot first: if its layout is unexpected we abort before writing anything.
BLOCK=vendor_boot;
IS_SLOT_DEVICE=auto;
NO_BLOCK_DISPLAY=1;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# The modules must match the kernel, so /vendor has to be writable before
# anything is flashed. That only works from recovery.
if ps -A 2>/dev/null | grep -v grep | grep -q zygote || ps 2>/dev/null | grep -v grep | grep -q zygote; then
  abort "Flash this zip from recovery: it replaces /vendor modules.";
fi;
VBLK=;
for i in /dev/block/mapper/vendor$SLOT /dev/block/by-name/vendor$SLOT; do
  [ -e $i ] && { VBLK=$i; break; };
done;
[ "$VBLK" ] || abort "vendor$SLOT not found. Aborting...";
VMNT=$AKHOME/vendor_rw;
umount /vendor 2>/dev/null; umount -l /vendor 2>/dev/null;
blockdev --setrw $VBLK 2>/dev/null;
mkdir -p $VMNT;
mount -t ext4 -o rw $VBLK $VMNT || abort "Could not mount vendor$SLOT read-write. Aborting...";
vfail() { umount $VMNT; abort "$1"; };
[ -d $VMNT/lib/modules ] || vfail "No /vendor/lib/modules. Aborting...";
touch $VMNT/lib/modules/.ak3_rw && rm -f $VMNT/lib/modules/.ak3_rw || vfail "vendor$SLOT is not writable. Aborting...";

# Everything we flash must be here. (AK3 moves Image/dtb/vendor_ramdisk away for its
# own multi-partition mode if they exist when ak3-core.sh is sourced, so the zip
# names them Image, vendor_dtb and vboot_modules and nothing else.)
for f in Image vendor_dtb dtbo.img vboot_modules/msm_drm.ko; do
  [ -s $AKHOME/$f ] || vfail "$f missing from the zip. Aborting...";
done;
ls $AKHOME/vendor_modules/*.ko >/dev/null 2>&1 || vfail "No vendor modules in the zip. Aborting...";

# vendor_boot: dtb and msm_drm.ko (loaded in first stage)
mv -f $AKHOME/Image $AKHOME/Image.boot;
mv -f $AKHOME/vendor_dtb $AKHOME/dtb;
ui_print " " "Flashing vendor_boot$SLOT...";
split_boot;
cd $SPLITIMG;
[ -f ramdisk.cpio ] || vfail "Unexpected vendor_boot layout (no ramdisk.cpio). Aborting...";
magiskboot cpio ramdisk.cpio "exists lib/modules/msm_drm.ko" || vfail "msm_drm.ko not in vendor_boot ramdisk. Aborting...";
magiskboot cpio ramdisk.cpio "add 0644 lib/modules/msm_drm.ko $AKHOME/vboot_modules/msm_drm.ko" || vfail "Patching vendor_boot ramdisk failed. Aborting...";
magiskboot cpio ramdisk.cpio "extract lib/modules/msm_drm.ko $AKHOME/msm_drm.check" && cmp -s $AKHOME/msm_drm.check $AKHOME/vboot_modules/msm_drm.ko || vfail "msm_drm.ko did not land in the vendor_boot ramdisk. Aborting...";
cd $AKHOME;
flash_boot;
## end vendor_boot install

# boot: new Image, the ramdisk (and any root in it) is kept; then dtbo
rm -f $AKHOME/dtb;
mv -f $AKHOME/Image.boot $AKHOME/Image || abort "Lost Image after vendor_boot. Restore your vendor_boot backup!";
BLOCK=boot;
NO_BLOCK_DISPLAY=1;
reset_ak;

ui_print " " "Flashing boot$SLOT...";
split_boot;
flash_boot;
flash_generic dtbo;
## end boot install

# vendor modules: replace the ones the ROM ships
ui_print " " "Updating /vendor/lib/modules...";
n=0;
for ko in $AKHOME/vendor_modules/*.ko; do
  dst=$VMNT/lib/modules/$(basename $ko);
  if [ -f $dst ]; then
    # Write in place so the file keeps its SELinux label.
    cat $ko > $dst || vfail "Writing $(basename $ko) failed. Aborting...";
    n=$((n + 1));
  fi;
done;
stale=;
for dst in $VMNT/lib/modules/*.ko; do
  [ -f $AKHOME/vendor_modules/$(basename $dst) ] || stale="$stale $(basename $dst)";
done;
sync;
umount $VMNT;
blockdev --setro $VBLK 2>/dev/null;
ui_print "Replaced $n modules.";
[ "$stale" ] && ui_print "Not built by this kernel, left as is:$stale";
true;
## end install
EOF

ZIP=$DIST/$KERNEL_NAME-vili-$KREL-$(date +%Y%m%d-%H%M).zip
(cd "$PKG" && zip -qr9 "$ZIP" . -x '*placeholder')
msg "Done: $ZIP"
