#!/usr/bin/env bash
# Update the vili repositories cloned by clone_all.sh to their latest commits.
# Run from the root of the AOSPA tree. Local changes in these repos are discarded.
# Flags: -k/--kernel calcite|calcite-su (asks when not given; Enter keeps the
#        branch the kernel is on now)
set -euo pipefail

ROOT_DIR="$PWD"

KERNEL_REQUEST=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -k|--kernel)
      [[ $# -ge 2 ]] || { echo "$1 needs a branch name" >&2; exit 1; }
      KERNEL_REQUEST="$2"; shift ;;
    --kernel=*) KERNEL_REQUEST="${1#*=}" ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done
RAW_URL="https://raw.githubusercontent.com/pa-kxshik/manifest/calcite"

SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/repos.sh" ]]; then
  source "$SCRIPT_DIR/repos.sh"
else
  source <(curl -fsSL "$RAW_URL/repos.sh")
fi

# Default to the branch the kernel is on now, so a plain update never switches.
KERNEL_CURRENT=""
if [[ -d "$ROOT_DIR/$KERNEL_PATH/.git" ]]; then
  KERNEL_CURRENT="$(git -C "$ROOT_DIR/$KERNEL_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
fi
case " ${KERNEL_BRANCHES[*]} " in
  *" $KERNEL_CURRENT "*) kernel_default="$KERNEL_CURRENT" ;;
  *) kernel_default=calcite ;;
esac
choose_kernel_branch "$KERNEL_REQUEST" "$kernel_default"

for entry in "${REPOS[@]}"; do
  IFS="|" read -r repo_url path branch <<< "$entry"
  [[ "$path" == "$KERNEL_PATH" ]] && branch="$KERNEL_BRANCH"
  target="$ROOT_DIR/$path"

  if [[ ! -d "$target/.git" ]]; then
    echo "[WARN]   $path is not cloned yet, skipping"
    continue
  fi

  echo "[UPDATE] $path ($branch)"
  git -C "$target" fetch --force --no-recurse-submodules "$repo_url" "$branch"
  git -C "$target" checkout -f -B "$branch" FETCH_HEAD
  git -C "$target" reset --hard FETCH_HEAD
  [[ "$path" == "$KERNEL_PATH" ]] && sync_kernel_submodules "$target"
done

if [[ -n "$KERNEL_CURRENT" && "$KERNEL_CURRENT" != "$KERNEL_BRANCH" ]]; then
  echo
  echo "Kernel switched from $KERNEL_CURRENT to $KERNEL_BRANCH."
  echo "Clean the old kernel build before the next build:"
  echo "  rm -rf out/target/product/vili/obj/KERNEL_OBJ"
fi

echo "Done updating all repositories."
