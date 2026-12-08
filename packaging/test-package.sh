#!/usr/bin/env bash
# Install a built package in a fresh distro container with its own package manager, then run fl doctor and fl setup
# (which downloads Wine and builds the prefix inside the bubblewrap sandbox) as a normal user on an Xvfb display.
#   packaging/test-package.sh IMAGE DIST_DIR     e.g. packaging/test-package.sh opensuse/tumbleweed dist
set -euo pipefail
img=$1; dist=$(cd "$2" && pwd)
case $img in
  ubuntu:*|debian:*)
    inst='apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq /dist/*.deb xvfb procps' ;;
  fedora:*)
    inst='dnf install -y -q /dist/*.rpm xorg-x11-server-Xvfb procps-ng' ;;
  opensuse/*)   # container images skip recommended packages; desktops install them
    inst='zypper -n -q --no-gpg-checks install --recommends --allow-unsigned-rpm /dist/*.rpm xorg-x11-server-Xvfb procps' ;;
  *) echo "unknown image $img"; exit 2 ;;
esac
docker run --rm --privileged -v "$dist:/dist:ro" "$img" bash -c "
  set -e
  $inst >/tmp/install.log 2>&1 || { tail -30 /tmp/install.log; echo 'package install failed'; exit 1; }
  echo '== installed'
  useradd -m tester
  su tester -c '
    set -e
    export XDG_RUNTIME_DIR=/tmp/rt DISPLAY=:99; mkdir -p /tmp/rt && chmod 700 /tmp/rt
    Xvfb :99 -nolisten tcp >/dev/null 2>&1 & sleep 2
    fl --version
    fl doctor || true
    timeout 900 fl setup
    echo \"== fl doctor after setup\"
    fl doctor | tee /tmp/doctor.txt || true
    # after setup, the only failure left: FL itself is not installed yet
    grep -q \"FAIL  FL Studio isn.t installed\" /tmp/doctor.txt
    [ \"\$(grep -c \"  FAIL  \" /tmp/doctor.txt)\" = 1 ] || { echo \"unexpected failures\"; exit 1; }
    grep -q \"ok    fonts FL and FLEX load by name\" /tmp/doctor.txt
    grep -q \"ok    noshape.so\" /tmp/doctor.txt
    echo \"== OK\"
  '
"
