#!/bin/bash
# -----------------------------------------------------------------------------
# riscv32-unknown-elf-{gcc,g++,c++,cpp,as,ld,ld.bfd} wrapper.
#
# Ubuntu ships a single multilib RISC-V bare-metal GCC (riscv64-unknown-elf-)
# that also contains all rv32 libraries. This wrapper presents it as a native
# riscv32 toolchain by adding 32-bit defaults when you do not pass your own:
#   gcc/g++/cpp/as : -march=rv32imac -mabi=ilp32
#   ld             : -m elf32lriscv
# Explicit -march / -mabi / -m flags (e.g. from the kernel Makefiles) win.
# Override the defaults with RV32_MARCH / RV32_MABI environment variables.
# -----------------------------------------------------------------------------
name=$(basename "$0")
tool=${name#riscv32-unknown-elf-}
real=riscv64-unknown-elf-$tool
march=${RV32_MARCH:-rv32imac}
mabi=${RV32_MABI:-ilp32}

has() { local p=$1; shift; for a in "$@"; do [[ $a == $p* ]] && return 0; done; return 1; }

extra=()
case "$tool" in
    gcc|g++|c++|cpp|as)
        has -march= "$@" || extra+=("-march=$march")
        has -mabi=  "$@" || extra+=("-mabi=$mabi")
        ;;
    ld|ld.bfd)
        has -m "$@" || extra+=(-m elf32lriscv)
        ;;
esac
exec "$real" "${extra[@]}" "$@"
