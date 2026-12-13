# =============================================================================
#  Linux Kernel Development Environment (Ubuntu 24.04 LTS)
#
#  Includes: GCC, LLVM/Clang, Rust (Rust-for-Linux ready), Python, SSH tools,
#  kernel build/config tools, cross compilers (arm, arm64, riscv64, riscv32),
#  OpenOCD (USB), GDB, QEMU, bridge-utils, htop, tree, valgrind.
#
#  The container logs in as root by default.
# =============================================================================
FROM ubuntu:24.04

LABEL description="Linux kernel development environment (GCC, Clang, Rust, QEMU, OpenOCD, cross toolchains)"

ARG DEBIAN_FRONTEND=noninteractive
ARG RUST_TOOLCHAIN=stable

ENV TZ=Etc/UTC \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# -----------------------------------------------------------------------------
# 1) Base system, GCC toolchain and general utilities
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl wget gnupg tzdata locales sudo \
        build-essential gcc g++ make cmake ninja-build autoconf automake libtool \
        pkg-config git git-email patch diffutils file less \
        vim nano bash-completion man-db \
        htop tree valgrind strace ltrace lsof \
        unzip zip xz-utils zstd lz4 lzop bzip2 p7zip-full \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 2) Linux kernel configuration & compilation tools (+ module builds)
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        bc bison flex cpio kmod rsync \
        libssl-dev libelf-dev libdw-dev libncurses-dev libncurses5-dev \
        dwarves \
        libcap-dev libnuma-dev libzstd-dev liblz4-dev liblzma-dev \
        device-tree-compiler u-boot-tools \
        ccache sparse coccinelle cscope universal-ctags \
        fakeroot debhelper dpkg-dev \
        busybox-static debootstrap e2fsprogs dosfstools mtools parted \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 3) LLVM / Clang toolchain (kernel builds with LLVM=1)
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        clang clang-tools clang-format clang-tidy clangd \
        llvm lld lldb libclang-dev \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 4) Cross compilers (GCC). Every prefix also gets a Clang driver in step 4b.
#    arm      : arm-linux-gnueabihf-   (Linux)   / arm-none-eabi-        (bare metal)
#    arm64    : aarch64-linux-gnu-     (Linux)
#    riscv64  : riscv64-linux-gnu-     (Linux)   / riscv64-unknown-elf-  (bare metal)
#    riscv32  : riscv32-unknown-elf-   (bare metal, wrapper over the multilib
#               riscv64-unknown-elf- toolchain which contains all rv32 libs)
#    libc for bare metal: picolibc (--specs=picolibc.specs) / newlib (arm)
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        gcc-arm-linux-gnueabihf g++-arm-linux-gnueabihf \
        gcc-aarch64-linux-gnu   g++-aarch64-linux-gnu \
        gcc-riscv64-linux-gnu   g++-riscv64-linux-gnu \
        gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf picolibc-riscv64-unknown-elf \
        gcc-arm-none-eabi binutils-arm-none-eabi libnewlib-arm-none-eabi picolibc-arm-none-eabi \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 5) Debugging: GDB (native + multiarch) and OpenOCD over USB
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        gdb gdb-multiarch gdbserver \
        openocd libusb-1.0-0 libusb-1.0-0-dev libftdi1-2 libhidapi-hidraw0 \
        usbutils udev \
        minicom picocom screen \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 6) QEMU (system + user-mode emulation) and firmware
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        qemu-system-arm qemu-system-misc qemu-system-x86 \
        qemu-user-static qemu-utils qemu-efi-aarch64 \
        opensbi u-boot-qemu ovmf \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 7) Networking: SSH utilities (Raspberry Pi access), bridge-utils, tools
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        openssh-client openssh-server sshpass \
        bridge-utils iproute2 iptables iputils-ping net-tools \
        dnsmasq-base tcpdump netcat-openbsd dnsutils traceroute nfs-common \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 8) Python development setup
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3 python3-dev python3-pip python3-venv pipx \
        python3-setuptools python3-wheel \
        python3-serial python3-yaml python3-ply python3-git python3-jinja2 \
    && ln -sf /usr/bin/python3 /usr/local/bin/python \
    && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# 9) Rust development setup (rustup, Rust-for-Linux requirements, cross targets)
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends bindgen \
    && rm -rf /var/lib/apt/lists/* \
    && curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
        | sh -s -- -y --no-modify-path --profile minimal \
              --default-toolchain ${RUST_TOOLCHAIN} \
              --component rust-src,rustfmt,clippy,rust-analyzer \
    && rustup target add \
        aarch64-unknown-linux-gnu \
        armv7-unknown-linux-gnueabihf \
        riscv64gc-unknown-linux-gnu \
        riscv32imac-unknown-none-elf \
        thumbv7em-none-eabihf \
    && chmod -R a+rwX ${RUSTUP_HOME} ${CARGO_HOME} \
    && rustc --version && cargo --version && bindgen --version

# Tell cargo which linker to use for each cross target
RUN mkdir -p ${CARGO_HOME} && printf '%s\n' \
    '[target.aarch64-unknown-linux-gnu]'      'linker = "aarch64-linux-gnu-gcc"' \
    '[target.armv7-unknown-linux-gnueabihf]'  'linker = "arm-linux-gnueabihf-gcc"' \
    '[target.riscv64gc-unknown-linux-gnu]'    'linker = "riscv64-linux-gnu-gcc"' \
    > ${CARGO_HOME}/config.toml

# -----------------------------------------------------------------------------
# 4b) Unified GCC + LLVM toolchain names for every prefix
#     <prefix>gcc / <prefix>g++ / <prefix>clang / <prefix>clang++ / <prefix>gdb
#     for x86_64-linux-gnu-, aarch64-linux-gnu-, arm-linux-gnueabihf-,
#     riscv64-linux-gnu-, riscv64-unknown-elf-, riscv32-unknown-elf-, arm-none-eabi-
#     (placed after GDB/Clang are installed; see scripts/install-toolchains.sh)
# -----------------------------------------------------------------------------
COPY scripts/gcc-riscv32.sh scripts/clang-baremetal.sh scripts/install-toolchains.sh /usr/local/lib/kdev/
RUN chmod +x /usr/local/lib/kdev/*.sh && /usr/local/lib/kdev/install-toolchains.sh

# -----------------------------------------------------------------------------
# 10) Root login, shell defaults, workspace (shared folder mount point)
# -----------------------------------------------------------------------------
RUN echo 'root:root' | chpasswd \
    && mkdir -p /workspace /root/.ssh && chmod 700 /root/.ssh \
    && mkdir -p /run/sshd \
    && sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config

COPY scripts/bashrc-extra.sh /etc/profile.d/kdev.sh
COPY scripts/check-env.sh   /usr/local/bin/check-env
RUN chmod +x /usr/local/bin/check-env \
    && echo '. /etc/profile.d/kdev.sh' >> /root/.bashrc

USER root
WORKDIR /workspace

CMD ["/bin/bash", "-l"]
