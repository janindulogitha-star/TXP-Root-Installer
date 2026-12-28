#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
EXECUTE=0
DEVICE=""

usage() {
    cat <<'EOF'
Usage: ./install.sh [--execute] [--device SERIAL]

By default, print the commands that would be run.

Options:
  --execute       Perform the rooted-device installation.
  --device SERIAL Use a specific ADB device.
  -h, --help      Show this help.

Requirements:
  adb must be installed and the Android device must be reachable.
  The device must permit adb root or provide root access for /system writes.
EOF
}

while (($#)); do
    case "$1" in
        --execute)
            EXECUTE=1
            ;;
        --device)
            shift
            (($#)) || { echo "Missing value for --device." >&2; exit 2; }
            DEVICE="$1"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

command -v adb >/dev/null 2>&1 || {
    echo "ADB is not installed. On Debian/Ubuntu: sudo apt install adb" >&2
    exit 1
}

required_assets=(
    "$ROOT_DIR/assets/libraries/su"
    "$ROOT_DIR/assets/libraries/busybox"
    "$ROOT_DIR/assets/libraries/libjbedvm.so"
    "$ROOT_DIR/assets/applications/Jbed.apk"
    "$ROOT_DIR/assets/applications/Superuser.apk"
    "$ROOT_DIR/assets/applications/BusyBox X.apk"
)

for asset in "${required_assets[@]}"; do
    [[ -f "$asset" ]] || {
        echo "Missing required asset: $asset" >&2
        exit 1
    }
done

if [[ -z "$DEVICE" ]]; then
    mapfile -t devices < <(adb devices | awk 'NR > 1 && $2 == "device" {print $1}')
    case "${#devices[@]}" in
        0)
            echo "No authorized ADB devices found." >&2
            exit 1
            ;;
        1)
            DEVICE="${devices[0]}"
            ;;
        *)
            echo "Multiple ADB devices found. Use --device SERIAL." >&2
            printf '  %s\n' "${devices[@]}" >&2
            exit 1
            ;;
    esac
fi

adb_cmd=(adb -s "$DEVICE")

abi="$("${adb_cmd[@]}" shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"
case "$abi" in
    armeabi*|arm64-v8a)
        ;;
    *)
        echo "Unsupported or unrecognized device ABI: ${abi:-unknown}" >&2
        echo "The bundled binaries are ARM-only." >&2
        exit 1
        ;;
esac

run() {
    printf ' +'
    printf ' %q' "$@"
    printf '\n'
    if ((EXECUTE)); then
        "$@"
    fi
}

echo "Target device: $DEVICE"
echo "Device ABI: $abi"
if ((EXECUTE)); then
    echo "WARNING: This attempts to write to /system and may brick the device."
else
    echo "Dry run only. Re-run with --execute to make changes."
fi

run "${adb_cmd[@]}" root
run "${adb_cmd[@]}" wait-for-device
run "${adb_cmd[@]}" remount
run "${adb_cmd[@]}" shell mount -o remount,rw /system
run "${adb_cmd[@]}" push "$ROOT_DIR/assets/libraries/su" /system/xbin/su
run "${adb_cmd[@]}" push "$ROOT_DIR/assets/libraries/busybox" /system/xbin/busybox
run "${adb_cmd[@]}" push "$ROOT_DIR/assets/libraries/libjbedvm.so" /system/lib/libjbedvm.so
run "${adb_cmd[@]}" shell chown 0.0 /system/xbin/su
run "${adb_cmd[@]}" shell chown 0.0 /system/xbin/busybox
run "${adb_cmd[@]}" shell chmod 06755 /system/xbin/su
run "${adb_cmd[@]}" shell chmod 06755 /system/xbin/busybox
run "${adb_cmd[@]}" install -r "$ROOT_DIR/assets/applications/Jbed.apk"
run "${adb_cmd[@]}" reboot
run "${adb_cmd[@]}" wait-for-device
run "${adb_cmd[@]}" install -r "$ROOT_DIR/assets/applications/Superuser.apk"
run "${adb_cmd[@]}" install -r "$ROOT_DIR/assets/applications/BusyBox X.apk"

echo "Installer complete."
