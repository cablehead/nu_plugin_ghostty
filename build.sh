#!/bin/sh
# Builds nu_plugin_ghostty with Zig 0.17.1 and libghostty-vt 1.0.1, patched
# with vt-rows-dropped.patch (see the README's Build section), for this
# machine, or for TARGET, such as x86_64-linux-musl, which makes one static
# binary for any x86_64 Linux, or x86_64-windows-gnu, which makes
# nu_plugin_ghostty.exe. libghostty-vt is built for the same target.
#
#   VT=<libghostty-vt install prefix> ZIG=<dir>/zig [TARGET=<zig target>] ./build.sh
set -eu
cd "$(dirname "$0")"
ZIG=${ZIG:-zig}
VT=${VT:?set VT to where the patched libghostty-vt is installed}
case "${TARGET:-$(uname -s)}" in
*windows* | MINGW* | MSYS* | CYGWIN*) LIB=ghostty-vt-static.lib OUT=nu_plugin_ghostty.exe ;;
*) LIB=libghostty-vt.a OUT=nu_plugin_ghostty ;;
esac
set -- ${TARGET:+-target "$TARGET"}
# Zig 0.17 has no @cImport: the C headers become c.zig here.
"$ZIG" translate-c "$@" -lc -I "$VT/include" cdeps.h > c.zig
"$ZIG" build-exe "$@" main.zig -lc "$VT/lib/$LIB" -O ReleaseSafe -femit-bin=$OUT
