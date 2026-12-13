# Kernel development shell defaults (sourced by root's login shell)

export PATH=/opt/cargo/bin:$PATH
export RUSTUP_HOME=/opt/rustup
export CARGO_HOME=/opt/cargo

# ccache speeds up repeated kernel builds (cache lives in the shared folder)
export CCACHE_DIR=/workspace/.ccache
export KBUILD_BUILD_USER=kdev
export KBUILD_BUILD_HOST=docker

# Quick cross-compile helpers:  e.g.  karm64 defconfig ; karm64 -j$(nproc)
alias kx86='make ARCH=x86_64'
alias karm='make ARCH=arm     CROSS_COMPILE=arm-linux-gnueabihf-'
alias karm64='make ARCH=arm64   CROSS_COMPILE=aarch64-linux-gnu-'
alias kriscv64='make ARCH=riscv   CROSS_COMPILE=riscv64-linux-gnu-'
alias kriscv32='make ARCH=riscv   CROSS_COMPILE=riscv64-linux-gnu-'   # use rv32_defconfig
alias kllvm='make LLVM=1'

alias ll='ls -alF'
PS1='\[\e[1;31m\]\u@kdev\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]# '
