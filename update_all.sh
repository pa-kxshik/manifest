#!/usr/bin/env bash
# Update the vili repositories cloned by clone_all.sh to their latest commits.
# Run from the root of the AOSPA tree. Local changes in these repos are discarded.
set -euo pipefail

ROOT_DIR="$PWD"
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

for entry in "${REPOS[@]}"; do
  IFS="|" read -r repo_url path branch <<< "$entry"
  target="$ROOT_DIR/$path"

  if [[ ! -d "$target/.git" ]]; then
    echo "[WARN]   $path is not cloned yet, skipping"
    continue
  fi

  echo "[UPDATE] $path ($branch)"
  git -C "$target" fetch --force --no-recurse-submodules "$repo_url" "$branch"
  git -C "$target" checkout -f -B "$branch" FETCH_HEAD
  git -C "$target" reset --hard FETCH_HEAD
done

echo "Done updating all repositories."
