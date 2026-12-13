# Linux Kernel Development Docker (Ubuntu 24.04)

## What's inside
| # | Feature | Packages / tools |
|---|---------|------------------|
| 1 | GCC | build-essential, gcc, g++, make, cmake, ninja |
| 2 | Rust | rustup (stable) + rust-src, rustfmt, clippy, rust-analyzer, bindgen; targets aarch64, armv7, riscv64gc, riscv32imac, thumbv7em |
| 3 | Python | python3, pip, venv, pipx, pyserial, pyyaml, ply, GitPython |
| 4 | SSH (Raspberry Pi) | openssh-client/server, sshpass, rsync, scp |
| 5 | LLVM | clang, lld, llvm, lldb, clang-format, clang-tidy, clangd, libclang |
| 6 | Kernel / modules | bc, bison, flex, libssl, libelf, libncurses (menuconfig), dwarves/pahole, kmod, cpio, dtc, u-boot-tools |
| 7 | OpenOCD over USB | openocd, libusb, libftdi, hidapi, usbutils (container is privileged, `/dev/bus/usb` mounted) |
| 8 | GDB | gdb, gdb-multiarch, gdbserver |
| 9 | QEMU | qemu-system-{arm,aarch64,riscv32,riscv64,x86_64}, qemu-user-static, OpenSBI, U-Boot, EFI firmware |
| 10 | Cross compilers (GCC **and** LLVM) | `aarch64-linux-gnu-`, `arm-linux-gnueabihf-`, `riscv64-linux-gnu-`, `riscv64-unknown-elf-`, `riscv32-unknown-elf-`, `arm-none-eabi-`, `x86_64-linux-gnu-`. See [Toolchains](#toolchains) |
| 11 | Kernel tooling | ccache, sparse, coccinelle, cscope, ctags, debootstrap, busybox-static |
| 12 | Shared folder | `./workspace` (host) ⇄ `/workspace` (container) |
| 13–16 | Utilities | bridge-utils, htop, tree, valgrind (+ strace, tcpdump, minicom, picocom) |
| 17 | Root login | container runs as `root` (password `root` for SSH) |
| 18 | Internet | Docker NAT network + public DNS; `apt-get update && apt-get install ...` works |

## Build & run
```bash
docker compose build             # first build takes a while
docker compose run --rm kdev     # interactive root shell in /workspace
check-env                        # inside the container: verifies every tool
```
Or keep it running and attach more shells:
```bash
docker compose up -d
docker exec -it kdev bash -l
```

## Toolchains
Every prefix has both a GCC and an LLVM driver, plus GDB:

| Prefix | GCC | LLVM | Typical use |
|--------|-----|------|-------------|
| `x86_64-linux-gnu-` | `gcc`, `g++` | `clang`, `clang++` | native kernel / QEMU x86 |
| `aarch64-linux-gnu-` | `gcc`, `g++` | `clang`, `clang++` | arm64 kernel, Raspberry Pi 3/4/5 (64-bit) |
| `arm-linux-gnueabihf-` | `gcc`, `g++` | `clang`, `clang++` | arm 32-bit kernel, Raspberry Pi (32-bit) |
| `riscv64-linux-gnu-` | `gcc`, `g++` | `clang`, `clang++` | riscv64 kernel / Linux apps (also rv32 kernels) |
| `riscv64-unknown-elf-` | `gcc`, `g++` | `clang`, `clang++` | riscv64 bare metal, OpenSBI, U-Boot |
| `riscv32-unknown-elf-` | `gcc`, `g++` | `clang`, `clang++` | riscv32 bare metal / MCUs |
| `arm-none-eabi-` | `gcc`, `g++` | `clang`, `clang++` | Cortex-M / bare-metal ARM |

Each prefix also has `<prefix>gdb` (which runs `gdb-multiarch`) and the binutils (`objdump`, `objcopy`, `readelf`, `nm`, ...).
Run `check-env` to build a test program with both compilers for every prefix.

```bash
aarch64-linux-gnu-gcc   hello.c -o hello-gcc
aarch64-linux-gnu-clang hello.c -o hello-clang       # same target, LLVM
riscv32-unknown-elf-gcc   --specs=picolibc.specs --oslib=semihost hello.c -o hello.elf
riscv32-unknown-elf-clang --oslib=semihost hello.c -o hello.elf
riscv32-unknown-elf-gcc -march=rv32imafc -mabi=ilp32f ...   # override the default rv32imac/ilp32
riscv64-unknown-elf-gcc -mcmodel=medany --specs=picolibc.specs --oslib=semihost hello.c -o hello64.elf
qemu-system-riscv32 -M virt -nographic -bios none -semihosting-config enable=on -kernel hello.elf
```

How the wrappers work:
- **Linux-target clang** (`aarch64-linux-gnu-clang`, ...) is a symlink to `clang`. Clang reads the target from its own name and links against the matching GCC sysroot and libraries.
- **`riscv32-unknown-elf-gcc/as/ld`** wrap the multilib `riscv64-unknown-elf-` toolchain, which already contains every rv32 library. The wrappers add `-march=rv32imac -mabi=ilp32` (and `-m elf32lriscv` for `ld`) only when you don't pass your own. Set `RV32_MARCH`/`RV32_MABI` to change the defaults.
- **Bare-metal clang** (`*-elf-clang`, `arm-none-eabi-clang`) is [scripts/clang-baremetal.sh](scripts/clang-baremetal.sh). It adds the target, picolibc headers, and at link time `crt0.o`, `picolibc.ld`, `-lc -lgcc` for the chosen multilib, then links with the target's GNU `ld`. GCC-style `--oslib=` and `--crt0=` options work. `-nostdlib`, `-nostartfiles` and `-T` are respected, so the wrappers also work for firmware or kernels that use their own linker script. Set `KDEV_CLANG_VERBOSE=1` to print the full command line.
- `riscv64-unknown-elf-gcc` is Ubuntu's own compiler and defaults to `-mcmodel=medlow`. Code placed at `0x80000000` (QEMU `virt`, picolibc's default layout) needs `-mcmodel=medany`. The clang wrapper passes it automatically.
- For the kernel, `make LLVM=1 ARCH=...` uses plain `clang`/`ld.lld` with `--target` and doesn't need these names. `CROSS_COMPILE=<prefix>` selects the GCC toolchain.

## Kernel examples
```bash
cd /workspace && git clone --depth 1 https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
cd linux

karm64 defconfig && karm64 -j$(nproc)                 # arm64 (GCC)
karm   multi_v7_defconfig && karm -j$(nproc)          # arm 32-bit
kriscv64 defconfig && kriscv64 -j$(nproc)             # riscv64
kriscv32 rv32_defconfig && kriscv32 -j$(nproc)        # riscv32
make LLVM=1 ARCH=arm64 defconfig && make LLVM=1 ARCH=arm64 -j$(nproc)   # clang
make menuconfig                                        # config UI
make LLVM=1 rustavailable                              # Rust-for-Linux check
```
Out-of-tree module:
```bash
make -C /workspace/linux M=$PWD ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- modules
```
Boot in QEMU (with GDB):
```bash
qemu-system-aarch64 -M virt -cpu cortex-a57 -m 1G -nographic \
  -kernel arch/arm64/boot/Image -append "console=ttyAMA0" -s -S
gdb-multiarch vmlinux -ex 'target remote :1234'
```

## Raspberry Pi over SSH
```bash
ssh pi@<pi-ip>
scp hello.ko pi@<pi-ip>:/tmp/
```
To reuse host keys, uncomment the `~/.ssh` volume in `docker-compose.yml`, then
`cp -r /root/.ssh-host/* /root/.ssh/ && chmod 600 /root/.ssh/id_*`.

## OpenOCD (USB JTAG/SWD)
Plug the probe in on the host, then inside the container:
```bash
lsusb
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg    # example
gdb-multiarch firmware.elf -ex 'target extended-remote :3333'
```
Ports 3333 (GDB), 4444 (telnet) and 1234 (QEMU gdbstub) are published to the host.

## Notes
- Files created in `/workspace` are owned by root on the host. Fix with
  `sudo chown -R $USER: workspace` on the host if needed.
- QEMU uses KVM acceleration automatically if the host has `/dev/kvm` (privileged mode); otherwise it falls back to TCG emulation (slower).
- No `docker compose` plugin? Install it with `sudo apt install docker-compose-v2`, or use plain docker:
  `docker build -t linux-kernel-dev:24.04 . && docker run -it --rm --privileged -v "$PWD/workspace:/workspace" -v /dev/bus/usb:/dev/bus/usb -v /run/udev:/run/udev:ro -p 3333:3333 -p 4444:4444 -p 1234:1234 linux-kernel-dev:24.04`
- For direct LAN access (e.g. bridging QEMU to your network), switch to `network_mode: host`.
- Ubuntu doesn't package a riscv32 *Linux* (glibc) user-space toolchain, so there is no `riscv32-linux-gnu-` prefix.
  A riscv32 kernel builds with `riscv64-linux-gnu-` (`rv32_defconfig`) or with `LLVM=1`. Bare-metal rv32 code uses `riscv32-unknown-elf-`.
