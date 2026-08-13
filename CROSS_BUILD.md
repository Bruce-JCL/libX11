# ARM64 交叉编译与完整 deb 打包

本工程固定使用 `/mnt/jiangchangliang/toolchain` 的 AArch64 GCC 和
`/mnt/jiangchangliang/sysroot` 的 Ubuntu 22.04 ARM64 依赖。使用较旧的
glibc ABI，可兼容 Ubuntu 22.04，并可向前运行在 Ubuntu 24.04。

```bash
./build.sh build
./build.sh deb
```

deb 统一输出到上级目录 `deb-packages/`，包括：`libx11-6`、
`libx11-xcb1`、`libx11-dev`、`libx11-xcb-dev` 和 `libx11-data`。

板端安装后可执行：

```bash
sudo apt-mark hold libx11-6 libx11-xcb1 libx11-dev libx11-xcb-dev libx11-data
```
