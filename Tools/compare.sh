#!/bin/sh
# Render both engines on the same machine, with the same Swift tests, fonts
# and bitmap context. The reference is the last all-Swift Cursor FX revision.
set -eu
cd "$(dirname "$0")/.."
base=9338528a93751a461c9c3bdd18747e810d0f9852
root=.build/compare
mkdir -p "$root/original" "$root/blood"
tmp=$(mktemp -d "$root/source.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

git archive --format=tar --output="$tmp/ref.tar" "$base" Sources
tar -xf "$tmp/ref.tar" -C "$tmp"
set --
for file in "$tmp"/Sources/*.swift; do
  case "$file" in */Launch.swift) continue ;; esac
  set -- "$@" "$file"
done
swiftc -target "$(uname -m)-apple-macosx14.0" "$@" \
  Tests/Herdr.swift Tests/Scenes.swift Tests/main.swift -o "$tmp/check"

render() {
  check=$1
  out=$2
  for style in gallery tentacle coral flock octopus candy whip; do
    "$check" "$out/$style.png" "--$style"
  done
  "$check" "$out" --scenes
}
render "$tmp/check" "$root/original"
render .build/check "$root/blood"
diff -qr "$root/original" "$root/blood"
echo "Matched gallery, six individual renders, 150 canvas frames and 40 synthetic pane frames."
