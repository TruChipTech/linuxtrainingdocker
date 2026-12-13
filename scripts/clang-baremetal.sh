#!/bin/bash
# -----------------------------------------------------------------------------
# Bare-metal LLVM/Clang driver wrapper.
#
# Installed as symlinks named after the target, e.g.:
#   riscv32-unknown-elf-clang   riscv32-unknown-elf-clang++
#   riscv64-unknown-elf-clang   riscv64-unknown-elf-clang++
#   arm-none-eabi-clang         arm-none-eabi-clang++
#
# Clang has no bare-metal runtime installed on Ubuntu, so this wrapper reuses
# the GCC toolchain's multilib libraries (libgcc) and picolibc (libc):
#   * compile:  adds --target, default -march/-mabi, picolibc headers
#   * link:     adds crt0.o, picolibc.ld, -lc -lgcc for the selected multilib
#               and links with the target's GNU ld (ld.lld 18 cannot parse
#               picolibc.ld; pass -fuse-ld=lld yourself with your own -T script)
# GCC picolibc.specs style options are understood too:
#   --oslib=semihost   link libsemihost (stdio over the debugger / QEMU)
#   --crt0=semihost    use crt0-semihost.o (also: hosted, minimal)
# -nostdlib / -nostartfiles / -nodefaultlibs / -T are respected, so it also
# works for kernels, bootloaders and firmware with their own linker scripts.
# Set KDEV_CLANG_VERBOSE=1 to print the final command line.
# -----------------------------------------------------------------------------
set -e
ldemul=() always=()
name=$(basename "$0")
tool=${name##*-}                 # clang | clang++
triple=${name%-*}                # e.g. riscv32-unknown-elf

case "$triple" in
    riscv32-unknown-elf)
        gcc=riscv64-unknown-elf-gcc; pico=riscv64-unknown-elf
        ld=riscv64-unknown-elf-ld; ldemul=(-Wl,-melf32lriscv)
        defaults=(-march=rv32imac -mabi=ilp32) ;;
    riscv64-unknown-elf)
        gcc=riscv64-unknown-elf-gcc; pico=riscv64-unknown-elf
        ld=riscv64-unknown-elf-ld
        defaults=(-march=rv64imac -mabi=lp64 -mcmodel=medany) ;;
    arm-none-eabi)
        gcc=arm-none-eabi-gcc; pico=arm-none-eabi
        ld=arm-none-eabi-ld; ldemul=(-Wl,--no-warn-execstack)
        always=(-fshort-enums)          # match GCC/picolibc AAPCS enum size
        defaults=(-mthumb -mcpu=cortex-m3 -mfloat-abi=soft) ;;
    *)  echo "$name: unknown target '$triple'" >&2; exit 1 ;;
esac

picodir=/usr/lib/picolibc/$pico

# Use the default -march/-mabi/-mcpu only if the user gave none of their own
arch=() args=() oslib=() crt0=crt0.o link=1 crt=1 libs=1 script=1 user_arch=0
for a in "$@"; do
    case "$a" in
        --oslib=*) oslib+=("-l${a#--oslib=}"); continue ;;
        --crt0=*)  crt0="crt0-${a#--crt0=}.o"; continue ;;
    esac
    args+=("$a")
    case "$a" in
        -march=*|-mabi=*|-mcpu=*|-mfloat-abi=*|-mfpu=*|-mthumb|-marm|-mcmodel=*)
            arch+=("$a"); user_arch=1 ;;
        -c|-S|-E|-M|-MM|-fsyntax-only) link=0 ;;
        -nostdlib)      crt=0; libs=0 ;;
        -nostartfiles)  crt=0 ;;
        -nodefaultlibs) libs=0 ;;
        -T|-T*|-Wl,-T*) script=0 ;;
        -fuse-ld=*|--ld-path=*) ld="" ;;
    esac
done
[ $user_arch -eq 0 ] && arch=("${defaults[@]}")

cmd=("clang${tool#clang}" "--target=$triple")
[ $user_arch -eq 0 ] && cmd+=("${defaults[@]}")
cmd+=("${always[@]}" -isystem "$picodir/include")

if [ $link -eq 1 ]; then
    # Ask GCC which multilib directory matches the chosen arch/abi
    mdir=$($gcc "${arch[@]}" -print-multi-directory)
    gcclib=$(dirname "$($gcc "${arch[@]}" -print-libgcc-file-name)")
    [ -n "$ld" ] && cmd+=("--ld-path=$(command -v $ld)" "${ldemul[@]}")
    cmd+=(-nostdlib)
    cmd+=("${args[@]}")
    [ $crt -eq 1 ]    && cmd+=("$picodir/lib/$mdir/$crt0")
    cmd+=(-L"$picodir/lib/$mdir" -L"$picodir/lib" -L"$gcclib")
    [ $script -eq 1 ] && cmd+=(-Tpicolibc.ld)
    [ $libs -eq 1 ] && cmd+=(-Wl,--start-group -lc "${oslib[@]}" -lgcc -Wl,--end-group)
else
    cmd+=("${args[@]}")
fi

[ -n "$KDEV_CLANG_VERBOSE" ] && echo "${cmd[*]}" >&2
exec "${cmd[@]}"
