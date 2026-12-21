#!/usr/bin/env bash
set -euo pipefail

if (( $# == 1 )) && [[ $1 == --help || $1 == -h ]]; then
  echo "Usage: ./release.sh [VERSION] (for example: ./release.sh 2.0.0)"
  exit 0
fi
if (( $# > 1 )); then
  echo "Usage: ./release.sh [VERSION]" >&2
  exit 1
fi

cd -- "$(dirname -- "$0")"

if [[ $(git branch --show-current) != main ]]; then
  echo "Switch to main before releasing." >&2
  exit 1
fi
if [[ -n $(git status --porcelain) ]]; then
  echo "Commit or stash your changes before releasing." >&2
  exit 1
fi

version=""
if (( $# == 1 )); then
  version=$1
  if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected a version such as 2.0.0 (without the v prefix)." >&2
    exit 1
  fi
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Install jq (brew install jq) to update the release version." >&2
  exit 1
fi

git fetch origin main --tags
if ! git merge-base --is-ancestor FETCH_HEAD HEAD; then
  echo "Local main is behind or has diverged from origin/main; synchronize it first." >&2
  exit 1
fi

if [[ -z $version ]]; then
  # Use the newer of the configured app version and all release tags,
  # then increment the minor (middle) number and reset the patch to zero.
  configured=$(jq -r '.version' src-tauri/tauri.conf.json)
  if [[ ! $configured =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected an app version such as 2.0.0 in src-tauri/tauri.conf.json." >&2
    exit 1
  fi
  IFS=. read -r major minor patch <<< "${configured#v}"
  major=$((10#$major))
  minor=$((10#$minor))
  patch=$((10#$patch))

  while IFS= read -r candidate; do
    [[ $candidate =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || continue
    IFS=. read -r tag_major tag_minor tag_patch <<< "${candidate#v}"
    tag_major=$((10#$tag_major))
    tag_minor=$((10#$tag_minor))
    tag_patch=$((10#$tag_patch))
    if (( tag_major > major ||
          (tag_major == major && tag_minor > minor) ||
          (tag_major == major && tag_minor == minor && tag_patch > patch) )); then
      major=$tag_major
      minor=$tag_minor
      patch=$tag_patch
    fi
  done < <(git tag --list)

  version="$major.$((minor + 1)).0"
fi

tag="v$version"
if git show-ref --verify --quiet "refs/tags/$tag"; then
  echo "Tag $tag already exists; choose another version." >&2
  exit 1
fi

release_config_tmp=$(mktemp)
trap 'rm -f -- "$release_config_tmp"' EXIT
jq --arg version "$version" '.version = $version' src-tauri/tauri.conf.json > "$release_config_tmp"
cat "$release_config_tmp" > src-tauri/tauri.conf.json
echo "Updated Tauri config to $version."

if ! read -r -p "Commit release: $tag and push main and $tag to origin? [y/N] " release_confirmation ||
   [[ ! $release_confirmation =~ ^[yY]$ ]]; then
  echo "Release cancelled. Tauri config remains at $version."
  exit 0
fi

echo "Releasing $tag from main..."
git add -- src-tauri/tauri.conf.json
# An explicit version may already match the config; still record the release.
git commit --allow-empty -m "release: $tag"
git push origin main
git tag "$tag"
git push origin "$tag"
echo "Release workflow started: https://github.com/flcp/haiq/actions"
echo "Review and publish the draft: https://github.com/flcp/haiq/releases"
