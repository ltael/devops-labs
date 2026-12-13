#!/bin/bash
set -euo pipefail

ROOTFS=/var/docker-chroot
MIRROR=https://download.astralinux.ru/astra/frozen/1.8_x86-64/1.8.7/main-repository/

sudo debootstrap \
  --arch=amd64 \
  --components=main,contrib,non-free \
  --include=ncurses-term,nano,locales \
  1.8_x86-64 \
  "$ROOTFS" \
  "$MIRROR"

sudo chroot "$ROOTFS" cat /etc/os-release
sudo chroot "$ROOTFS" apt-get clean

sudo tar --numeric-owner --one-file-system \
  --exclude='./proc/*' \
  --exclude='./sys/*' \
  --exclude='./dev/*' \
  --exclude='./run/*' \
  -czf - -C "$ROOTFS" . > "$HOME/astra-rootfs.tar.gz"

ls -lh "$HOME/astra-rootfs.tar.gz"
