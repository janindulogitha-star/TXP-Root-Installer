TXP-Root-Installer
==================

SuperUser installer

Designed to attempt root on ICS, SnapDragon , and ARM based android devices. Not tested on other CPUs/architectures. Use with caution.

Linux installer
---------------

ADB is required:

    sudo apt install adb

Preview the commands for a connected, authorized Android device:

    ./install.sh

Run the installation:

    ./install.sh --execute

Use `./install.sh --device SERIAL` when multiple devices are connected. The
script only supports ARM/ARM64 devices and may fail on devices that do not
allow `/system` to be remounted or permit `adb root`.
