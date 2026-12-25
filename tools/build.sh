#!/bin/sh
# Makes the Linux and Windows builds in build/. Needs the Godot 4.8 export templates.
set -e
cd "$(dirname "$0")/.."
mkdir -p build
touch build/.gdignore
rm -f build/kernel-clash-linux.tar.gz build/kernel-clash-windows.zip
for system in Linux Windows; do
	case $system in
		Linux) out=build/kernel-clash; file=kernel-clash.x86_64 ;;
		Windows) out=build/kernel-clash-windows; file=kernel-clash.exe ;;
	esac
	mkdir -p "$out/licenses"
	./godot --headless --export-release $system "$out/$file"
	cp CREDITS.md README.md "$out/"
	cp licenses/* "$out/licenses/"
	./godot --headless --no-header --script res://tools/engine_license.gd > "$out/licenses/godot.txt"
done
tar -C build -czf build/kernel-clash-linux.tar.gz kernel-clash
(cd build && zip -qr kernel-clash-windows.zip kernel-clash-windows)
ls -lh build/*.tar.gz build/*.zip
