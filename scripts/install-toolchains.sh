#!/bin/bash
# -----------------------------------------------------------------------------
# Creates prefixed GCC + LLVM toolchain commands in /usr/local/bin so every
# target is visible as  <prefix>gcc  and  <prefix>clang :
#
#   prefix                   GCC                 LLVM/Clang
#   x86_64-linux-gnu-        native (Ubuntu)     symlink -> clang
#   aarch64-linux-gnu-       Ubuntu package      symlink -> clang
#   arm-linux-gnueabihf-     Ubuntu package      symlink -> clang
#   riscv64-linux-gnu-       Ubuntu package      symlink -> clang
#   riscv64-unknown-elf-     Ubuntu package      clang-baremetal wrapper
#   riscv32-unknown-elf-     gcc-riscv32 wrapper clang-baremetal wrapper
#   arm-none-eabi-           Ubuntu package      clang-baremetal wrapper
#
# Clang picks its target from the program name, so the Linux-target symlinks
# need no wrapper. Each prefix also gets  <prefix>gdb -> gdb-multiarch.
# -----------------------------------------------------------------------------
set -euo pipefail
BIN=/usr/local/bin
LIB=/usr/local/lib/kdev
cd "$BIN"

link() {   # link <target> <name>  (never shadow a real binary)
    if [ -e "/usr/bin/$2" ]; then return 0; fi
    ln -sf "$1" "$BIN/$2"
}

# --- riscv32-unknown-elf- : GCC + binutils on top of riscv64-unknown-elf- ----
for t in gcc g++ c++ cpp as ld ld.bfd; do
    link "$LIB/gcc-riscv32.sh" "riscv32-unknown-elf-$t"
done
for t in ar ranlib nm objcopy objdump readelf size strings strip addr2line \
         c++filt elfedit gprof gcc-ar gcc-nm gcc-ranlib gcov; do
    [ -e "/usr/bin/riscv64-unknown-elf-$t" ] && \
        link "/usr/bin/riscv64-unknown-elf-$t" "riscv32-unknown-elf-$t"
done

# --- Clang for Linux targets (target inferred from the name) -----------------
for p in x86_64-linux-gnu aarch64-linux-gnu arm-linux-gnueabihf riscv64-linux-gnu; do
    link /usr/bin/clang   "$p-clang"
    link /usr/bin/clang++ "$p-clang++"
done

# --- Clang for bare-metal targets (wrapper adds picolibc + libgcc) -----------
for p in riscv32-unknown-elf riscv64-unknown-elf arm-none-eabi; do
    link "$LIB/clang-baremetal.sh" "$p-clang"
    link "$LIB/clang-baremetal.sh" "$p-clang++"
done

# --- GDB for every prefix ----------------------------------------------------
for p in aarch64-linux-gnu arm-linux-gnueabihf riscv64-linux-gnu \
         riscv64-unknown-elf riscv32-unknown-elf arm-none-eabi; do
    link /usr/bin/gdb-multiarch "$p-gdb"
done

echo "Installed toolchain commands:"
ls -1 "$BIN" | grep -E -- '-(gcc|clang|gdb)$' | sort | sed 's/^/  /'
