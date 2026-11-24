#!/bin/sh
# Builds nu_plugin_ghostty on macOS with Zig 0.17.1 and libghostty-vt 1.0.1,
# patched with vt-rows-dropped.patch (see the README's Build section).
#
#   VT=<libghostty-vt install prefix> ZIG=<dir>/zig ./build.sh
set -eu
cd "$(dirname "$0")"
ZIG=${ZIG:-zig}
VT=${VT:?set VT to where the patched libghostty-vt is installed}
# Zig 0.17 has no @cImport: the C headers become c.zig here.
"$ZIG" translate-c -lc -I "$VT/include" cdeps.h > c.zig
"$ZIG" build-exe main.zig -lc "$VT/lib/libghostty-vt.a" -O ReleaseSafe -femit-bin=nu_plugin_ghostty
