#!/bin/sh
set -eu

out=$(mktemp -d)
before=$out/before.txt
gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '.[] | select(.tag_name | startswith("files-")) | "\(.published_at) \(.id)"' > "$out/releases"
sort -r "$out/releases" | head -n 3 > "$out/newest"
while read -r _ release; do
  gh api --paginate "repos/$GITHUB_REPOSITORY/releases/$release/assets?per_page=100" --jq '.[] | select(.state == "uploaded" and (.name | endswith(".txt"))) | "\(.created_at) \(.id) \(.name)"' >> "$out/lists"
done < "$out/newest"
tag=
if [ -e "$out/lists" ]; then
  sort -r "$out/lists" | head -n 5 > "$out/last"
  while read -r _ asset name; do
    if gh api -H 'Accept: application/octet-stream' "repos/$GITHUB_REPOSITORY/releases/assets/$asset" > "$before" &&
      tag=$(python3 tools/changed_files.py "$out" --before "$before"); then
      echo "The version before: $name"
      break
    fi
    echo "::warning::$name cannot be used as the version before"
    tag=
  done < "$out/last"
fi
if [ -z "$tag" ]; then tag=$(python3 tools/changed_files.py "$out"); fi

version=$(tr -d '[:space:]' < version.txt)
if cmp -s "$before" "$out/$tag/$version.txt"; then
  echo "Nothing changed since the last push"
  echo 'changed=no' >> "$GITHUB_OUTPUT"
  exit 0
fi
if ! gh release view "$tag" > /dev/null 2>&1; then
  gh release create "$tag" --target "$GITHUB_SHA" --prerelease --latest=false --title "Files for updates, ${tag#files-}" \
    --notes "RV Friends reads these files by itself when it updates. There is nothing here to download by hand."
fi
release=$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" --jq .id)
gh api --paginate "repos/$GITHUB_REPOSITORY/releases/$release/assets?per_page=100" --jq '.[] | select(.state == "uploaded") | "\(.name) \(.size)"' > "$out/online"
for pack in "$out/$tag"/*.pack; do
  if [ ! -e "$pack" ] || grep -qxF "$(basename "$pack") $(stat -c %s "$pack")" "$out/online"; then continue; fi
  gh release upload "$tag" "$pack" --clobber
done
gh release upload "$tag" "$out/$tag/$version.txt" --clobber
ls -l "$out/$tag"
echo 'changed=yes' >> "$GITHUB_OUTPUT"
