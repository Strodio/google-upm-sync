#!/bin/bash
set -e

GOOGLE_REGISTRY="https://dl.google.com/games/registry/unity/"
ARCHIVE="https://developers.google.com/unity/archive"
SYNC_COUNT=${SYNC_COUNT:-3}
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

PACKAGES=()
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -z "$line" || "$line" =~ ^# ]] && continue
  PACKAGES+=("$line")
done < "$(dirname "$0")/../packages.txt"

echo "=== Fetching Google archive ==="
ARCHIVE_HTML=$(curl -sSf "$ARCHIVE")

for pkg in "${PACKAGES[@]}"; do
  echo ""
  echo "=== $pkg ==="

  TARGET_VERSIONS=$(echo "$ARCHIVE_HTML" | grep -oP "${pkg}-\K\d+\.\d+\.\d+(?=\.tgz)" | sort -Vu | tail -"$SYNC_COUNT")

  if [ -z "$TARGET_VERSIONS" ]; then
    echo "  No versions found, skipping"
    continue
  fi

  PUBLISHED=$(npm view "$pkg" versions --json 2>/dev/null | jq -r '.[]' 2>/dev/null || true)

  for ver in $TARGET_VERSIONS; do
    if echo "$PUBLISHED" | grep -qF "\"$ver\"" || echo "$PUBLISHED" | grep -qFx "$ver"; then
      echo "  $pkg@$ver already published, skipping"
      continue
    fi

    TGZ="$TMPDIR/${pkg}-${ver}.tgz"
    echo "  Downloading $pkg@$ver ..."
    curl -sSf "${GOOGLE_REGISTRY}${pkg}/${pkg}-${ver}.tgz" --output "$TGZ"

    echo "  Publishing $pkg@$ver ..."
    npm publish "$TGZ" --registry "$NPM_REGISTRY" --access public
    echo "  Done."
  done
done

echo ""
echo "=== Sync complete ==="
