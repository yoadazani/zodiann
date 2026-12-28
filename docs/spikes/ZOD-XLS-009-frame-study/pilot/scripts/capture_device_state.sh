#!/bin/sh
# Read-only device-state capture for the ZOD-XLS-009 frame-study pilot.
# Usage: ADB_SERIAL=<device id> sh capture_device_state.sh <label> <out dir>
# The serial comes from the environment and is never written to the output.
set -u
label="$1"; out="$2"; mkdir -p "$out"
a() { adb -s "$ADB_SERIAL" shell "$@"; }
{
  echo "label: $label"
  echo "host time: $(date '+%Y-%m-%d %H:%M:%S')"
  echo "== model / android"; a getprop ro.product.model; a getprop ro.build.version.release
  echo "== battery"; a dumpsys battery | grep -E "AC powered|USB powered|status|health|level|temperature"
  echo "== thermal status"; a dumpsys thermalservice | grep -E "Thermal Status|mStatus|Cached temperatures|mValue|mName" | head -20
  echo "== brightness"; a settings get system screen_brightness; a settings get system screen_brightness_mode
  echo "== refresh rate"; a dumpsys display | grep -E "renderFrameRate|mActiveModeId|refreshRate" | head -4
  echo "== wakefulness"; a dumpsys power | grep -E "mWakefulness=|Display Power: state="
  echo "== foreground"; a dumpsys activity activities | grep -E "topResumedActivity|ResumedActivity" | head -2
  echo "== zodiann packages"; a pm list packages | grep -i zodiann
  echo "== memory"; a cat /proc/meminfo | grep -E "MemTotal|MemAvailable"
} > "$out/$label.txt" 2>&1
