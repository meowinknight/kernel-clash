#!/bin/sh
# Makes the Linux build in build/. Needs the Godot 4.8 export templates.
set -e
cd "$(dirname "$0")/.."
out=build/kernel-clash
mkdir -p "$out/licenses" build
touch build/.gdignore
./godot --headless --export-release Linux "$out/kernel-clash.x86_64"
cp CREDITS.md README.md "$out/"
cp licenses/* "$out/licenses/"
./godot --headless --no-header --script res://tools/engine_license.gd > "$out/licenses/godot.txt"
tar -C build -czf build/kernel-clash-linux.tar.gz kernel-clash
ls -lh build/kernel-clash-linux.tar.gz "$out"
