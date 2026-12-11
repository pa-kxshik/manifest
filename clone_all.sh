#!/usr/bin/env bash
# Clone the vili repositories into an AOSPA calcite tree.
# Run from the root of the tree.
# Flags: --clean/--remove, --no-clean, --full,
#        -k/--kernel calcite|calcite-su (asks when not given)
set -euo pipefail

ROOT_DIR="$PWD"
RAW_URL="https://raw.githubusercontent.com/pa-kxshik/manifest/calcite"

FULL_CLONE=false
CLEAN_FIRST=""
KERNEL_REQUEST=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --full) FULL_CLONE=true ;;
    --clean|--remove) CLEAN_FIRST=true ;;
    --no-clean) CLEAN_FIRST=false ;;
    -k|--kernel)
      [[ $# -ge 2 ]] || { echo "$1 needs a branch name" >&2; exit 1; }
      KERNEL_REQUEST="$2"; shift ;;
    --kernel=*) KERNEL_REQUEST="${1#*=}" ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

if [[ ! -f "$ROOT_DIR/build/envsetup.sh" ]]; then
  echo "Run this from the root of the AOSPA source tree." >&2
  exit 1
fi

# Load the repository list next to this script, or from GitHub when piped.
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/repos.sh" ]]; then
  source "$SCRIPT_DIR/repos.sh"
else
  source <(curl -fsSL "$RAW_URL/repos.sh")
fi

choose_kernel_branch "$KERNEL_REQUEST" calcite

if [[ -z "$CLEAN_FIRST" ]]; then
  if [[ -t 0 ]]; then
    read -r -p "Remove existing directories first? [y/N]: " clean_choice
    case "${clean_choice:-n}" in
      y|Y|yes|YES) CLEAN_FIRST=true ;;
      *) CLEAN_FIRST=false ;;
    esac
  else
    CLEAN_FIRST=false
  fi
fi

for entry in "${REPOS[@]}"; do
  IFS="|" read -r repo_url path branch <<< "$entry"
  [[ "$path" == "$KERNEL_PATH" ]] && branch="$KERNEL_BRANCH"
  target="$ROOT_DIR/$path"

  if [[ "$CLEAN_FIRST" == true && -e "$target" ]]; then
    echo "[REMOVE] $path"
    rm -rf "$target"
  fi

  if [[ -d "$target/.git" ]]; then
    echo "[SKIP]   $path already exists"
    if [[ "$path" == "$KERNEL_PATH" ]]; then
      current="$(git -C "$target" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
      [[ "$current" == "$branch" ]] || \
        echo "[NOTE]   $path is on '$current', not '$branch': run update_all.sh -k $branch to switch"
    fi
    continue
  fi

  mkdir -p "$(dirname "$target")"
  echo "[CLONE]  $repo_url ($branch) -> $path"
  if [[ "$FULL_CLONE" == true ]]; then
    git clone -b "$branch" "$repo_url" "$target"
  else
    git clone --depth=1 -b "$branch" "$repo_url" "$target"
  fi
  [[ "$path" == "$KERNEL_PATH" ]] && sync_kernel_submodules "$target"
done

echo "Done cloning all repositories."
