#!/usr/bin/env bash
# Clone the vili repositories into an AOSPA calcite tree.
# Run from the root of the tree. Flags: --clean/--remove, --no-clean, --full
set -euo pipefail

ROOT_DIR="$PWD"
RAW_URL="https://raw.githubusercontent.com/pa-kxshik/manifest/calcite"

FULL_CLONE=false
CLEAN_FIRST=""
for arg in "$@"; do
  case "$arg" in
    --full) FULL_CLONE=true ;;
    --clean|--remove) CLEAN_FIRST=true ;;
    --no-clean) CLEAN_FIRST=false ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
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
  target="$ROOT_DIR/$path"

  if [[ "$CLEAN_FIRST" == true && -e "$target" ]]; then
    echo "[REMOVE] $path"
    rm -rf "$target"
  fi

  if [[ -d "$target/.git" ]]; then
    echo "[SKIP]   $path already exists"
    continue
  fi

  mkdir -p "$(dirname "$target")"
  echo "[CLONE]  $repo_url ($branch) -> $path"
  if [[ "$FULL_CLONE" == true ]]; then
    git clone -b "$branch" "$repo_url" "$target"
  else
    git clone --depth=1 -b "$branch" "$repo_url" "$target"
  fi
done

echo "Done cloning all repositories."
