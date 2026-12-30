#!/bin/sh
# Render both engines on the same machine, with the same Swift tests, fonts
# and bitmap context. The reference is the last all-Swift Cursor FX revision.
set -eu
cd "$(dirname "$0")/.."
base=9338528a93751a461c9c3bdd18747e810d0f9852
root=.build/compare
mkdir -p "$root"
tmp=$(mktemp -d "$root/source.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

git archive --format=tar --output="$tmp/ref.tar" "$base" Sources
tar -xf "$tmp/ref.tar" -C "$tmp"
set --
for file in "$tmp"/Sources/*.swift; do
  case "$file" in */Launch.swift) continue ;; esac
  set -- "$@" "$file"
done
swiftc -DREFERENCE -target "$(uname -m)-apple-macosx14.0" "$@" \
  Tests/Herdr.swift Tests/Scenes.swift Tests/Trace.swift Tests/main.swift -o "$tmp/check"

"$tmp/check" --trace-reference | .build/check --trace-compare

render() {
  check=$1
  out=$2
  mkdir -p "$out/scenes"
  for style in gallery tentacle coral flock octopus candy whip; do
    "$check" "$out/$style.png" "--$style"
  done
  # Tentacle.png and tentacle.png are the same file on most Mac volumes.
  "$check" "$out/scenes" --scenes
  set -- "$out"/*.png "$out"/scenes/*.png
  if [ "$#" -ne 15 ]; then
    echo "Expected 15 images in $out, found $#" >&2
    exit 1
  fi
  for image do test -s "$image"; done
}
# Compare only fresh output, and retain both sides for diagnosis on a mismatch.
export COMPARE_ORIGINAL=1
render "$tmp/check" "$tmp/original"
render .build/check "$tmp/blood"
cp -R "$tmp/original" "$tmp/blood" "$root/"
diff -qr "$tmp/original" "$tmp/blood"
echo "Matched gallery, six individual renders, 150 canvas frames and 40 synthetic pane frames."
