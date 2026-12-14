#!/usr/bin/env bash
set -euo pipefail

if [ -z "${1:-}" ]; then
	echo "Usage: $(basename "$0") <vm>" >&2
	exit 1
fi

VM="$1"
DEVICE="sys-usb:4-7"

INUSE=$(qvm-device usb ls | awk -v m="$DEVICE" '$1==m {print $10}')
if [ -n "$INUSE" ]; then
	qvm-device usb d "$INUSE" "$DEVICE"
else
	qvm-device usb a "$VM" "$DEVICE"
fi
