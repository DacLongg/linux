# Kernel Project Layout (Raspberry Pi 3)

## Structure
- `project/boards/rpi3.env`: board-level variables (arch, dtb, toolchain prefix).
- `project/configs/rpi3.fragment`: config fragment applied on top of `arm64 defconfig`.
- `project/scripts/build-rpi3.sh`: clean out-of-tree build into `out/rpi3`.
- `project/scripts/build-uboot-rpi3.sh`: build U-Boot for Pi3 into `out/u-boot-rpi3`.
- `project/configs/uboot-rpi3.fragment`: U-Boot config overrides for Pi3.
- `project/scripts/stage-rpi3.sh`: copy `kernel8.img` + DTB to boot partition and install modules.
- `project/rootfs-overlay/`: files copied into target rootfs during stage.
- `project/scripts/clean.sh`: full clean (`mrproper`) and remove `out/`, `artifacts/`.
- `out/rpi3`: build output (ignored by git).
- `artifacts/rpi3`: packaged boot artifacts (ignored by git).

## Build From Scratch
```bash
./project/scripts/clean.sh
./project/scripts/build-rpi3.sh
```

Default build is board-only: `Image + modules + bcm2837-rpi-3-b.dtb`.

Build all ARM64 DTBs only when needed:
```bash
./project/scripts/build-rpi3.sh --all-dtbs
```

## Configure Kernel (Any Board)
1. Identify architecture and device tree for the board.
2. Start from architecture defconfig.
3. Apply your board fragment.
4. Tune with `menuconfig`.
5. Freeze final minimal config.

Example flow:
```bash
export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export O=$PWD/out/<board-name>

make O=$O defconfig
./scripts/kconfig/merge_config.sh -m -O $O $O/.config project/configs/<board>.fragment
make O=$O olddefconfig
make O=$O menuconfig
make O=$O olddefconfig
make O=$O savedefconfig
```

Notes:
- Keep board-specific overrides in `project/configs/<board>.fragment`.
- Use `scripts/diffconfig` to compare configs:
```bash
scripts/diffconfig out/<board-name>/.config out/<other-board>/.config
```

## Stage To SD Card
```bash
./project/scripts/stage-rpi3.sh /media/$USER/bootfs /media/$USER/rootfs
```

## Sample App (Systemd Service)
Sample app source (C) is in:
- `project/apps/sample-app/main.c`
- `project/scripts/build-sample-app.sh`

Systemd files are in:
- `project/rootfs-overlay/etc/systemd/system/sample-app.service`
- `project/rootfs-overlay/etc/default/sample-app`

`stage-rpi3.sh` automatically copies `project/rootfs-overlay` into rootfs, so
`sample-app.service` is enabled by default via:
- `project/rootfs-overlay/etc/systemd/system/multi-user.target.wants/sample-app.service`

`stage-rpi3.sh` also cross-compiles the C app and places binary at:
- `/usr/local/bin/sample-app` in target rootfs

## Use U-Boot (Optional)
U-Boot source is expected at `third_party/u-boot` by default.
U-Boot build flow is: `defconfig -> merge project/configs/uboot-rpi3.fragment -> olddefconfig -> build`.

Build U-Boot:
```bash
./project/scripts/build-uboot-rpi3.sh
```

Stage Linux + modules + U-Boot:
```bash
./project/scripts/stage-rpi3.sh --with-uboot /media/$USER/bootfs /media/$USER/rootfs
```

This creates:
- `/boot/u-boot.bin`
- `/boot/Image` and `/boot/bcm2837-rpi-3-b.dtb`
- `/boot/extlinux/extlinux.conf`
- `/boot/config.uboot.txt` (snippet to merge into `config.txt`)

Merge `config.uboot.txt` lines into your `config.txt` to chainload U-Boot.

## Raspberry Pi Boot Config
Use this in `config.txt` on boot partition:

```ini
arm_64bit=1
kernel=kernel8.img
device_tree=bcm2837-rpi-3-b.dtb
enable_uart=1
```
