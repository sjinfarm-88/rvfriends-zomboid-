#!/bin/sh
set -eu

mods=$1
tools=$(dirname "$0")
tag=models-$GITHUB_RUN_NUMBER
out=$(mktemp -d)
gh api --paginate "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '.[].assets[] | select(.state == "uploaded" and (.name | endswith(".txt"))) | "\(.created_at) \(.id) \(.name)"' > "$out/online"
sort -r "$out/online" > "$out/lists"
for folder in "$mods"/*/; do
  mod=$(basename "$folder")
  asset=$(awk -v name="$mod.txt" '$3 == name { print $2; exit }' "$out/lists")
  set --
  if [ -n "$asset" ]; then
    gh api -H 'Accept: application/octet-stream' "repos/$GITHUB_REPOSITORY/releases/assets/$asset" > "$out/before.txt"
    set -- --before "$out/before.txt"
  fi
  list=$(python3 "$tools/model_files.py" "$out" "$folder" --number "$GITHUB_RUN_NUMBER" --repository "$GITHUB_REPOSITORY" "$@")
  if [ -n "$asset" ] && cmp -s "$out/before.txt" "$list"; then
    echo "$mod: nothing changed"
    continue
  fi
  if ! gh release view "$tag" > /dev/null 2>&1; then
    gh release create "$tag" --target "$GITHUB_SHA" --title "Models $GITHUB_RUN_NUMBER" \
      --notes "The RV Friends setup reads these files by itself. There is nothing here to download by hand."
  fi
  for pack in "$out/$tag/$mod"-*.pack; do
    if [ -e "$pack" ]; then gh release upload "$tag" "$pack" --clobber; fi
  done
  gh release upload "$tag" "$list" --clobber
  echo "$mod: its list for installer/models/ is https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/$mod.txt"
done
