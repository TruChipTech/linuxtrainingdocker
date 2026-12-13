#!/bin/bash
# Prints the version of every tool in the image, so you can confirm the setup.

check() {
    local name="$1"; shift
    if out=$("$@" 2>&1 | head -n1); then
        printf '  [ OK ] %-24s %s\n' "$name" "$out"
    else
        printf '  [FAIL] %-24s %s\n' "$name" "$out"
    fi
}

echo "== Compilers =="
check gcc                  gcc --version
check clang                clang --version
check ld.lld               ld.lld --version
check rustc                rustc --version
check cargo                cargo --version
check bindgen              bindgen --version
check python3              python3 --version
echo "== Toolchains: build a test program with GCC and LLVM for every prefix =="
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
printf '#include <stdio.h>\nint main(void){ printf("hi\\n"); return 0; }\n' > "$tmp/t.c"
printf '%-24s %-8s %-8s %s\n' "  prefix" "gcc" "clang" "output (from clang)"
for p in x86_64-linux-gnu- aarch64-linux-gnu- arm-linux-gnueabihf- riscv64-linux-gnu- \
         riscv64-unknown-elf- riscv32-unknown-elf- arm-none-eabi-; do
    case $p in
        riscv64-unknown-elf-) gflags="-mcmodel=medany --specs=picolibc.specs --oslib=semihost"; cflags="--oslib=semihost" ;;
        *-elf-|*-eabi-) gflags="--specs=picolibc.specs --oslib=semihost"; cflags="--oslib=semihost" ;;
        *)              gflags=""; cflags="" ;;
    esac
    g=FAIL; c=FAIL
    ${p}gcc   $gflags "$tmp/t.c" -o "$tmp/g" >/dev/null 2>&1 && g=OK
    ${p}clang $cflags "$tmp/t.c" -o "$tmp/c" >/dev/null 2>&1 && c=OK
    info=$( [ $c = OK ] && file -b "$tmp/c" | cut -d, -f1-2 )
    printf '  %-22s %-8s %-8s %s\n' "$p" "$g" "$c" "$info"
done
echo "== Debug / emulation =="
check gdb                  gdb --version
check gdb-multiarch        gdb-multiarch --version
check openocd              openocd --version
check qemu-system-aarch64  qemu-system-aarch64 --version
check qemu-system-arm      qemu-system-arm --version
check qemu-system-riscv64  qemu-system-riscv64 --version
check qemu-system-riscv32  qemu-system-riscv32 --version
check qemu-system-x86_64   qemu-system-x86_64 --version
echo "== Kernel tools =="
check make                 make --version
check bison                bison --version
check flex                 flex --version
check pahole               pahole --version
check dtc                  dtc --version
echo "== Utilities =="
check ssh                  ssh -V
check brctl                brctl --version
check htop                 htop --version
check tree                 tree --version
check valgrind             valgrind --version
echo "== Runtime =="
echo "  user      : $(whoami)"
echo "  USB bus   : $(ls /dev/bus/usb 2>/dev/null | wc -l) bus(es) visible ($(lsusb 2>/dev/null | wc -l) devices)"
echo "  KVM       : $([ -e /dev/kvm ] && echo available || echo not available)"
echo "  internet  : $(curl -s -o /dev/null -m 5 -w '%{http_code}' https://archive.ubuntu.com/ >/dev/null 2>&1 && echo reachable || echo NOT reachable)"
