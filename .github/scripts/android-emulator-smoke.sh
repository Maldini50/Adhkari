#!/usr/bin/env bash
set -euo pipefail

adb wait-for-device

# The emulator runner may expose ADB before Android system services finish booting.
booted=0
for attempt in $(seq 1 180); do
  if [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]; then
    booted=1
    break
  fi
  echo "Waiting for Android boot completion (${attempt}/180)..."
  sleep 5
done

if [[ "$booted" -ne 1 ]]; then
  echo "Android emulator did not finish booting within 15 minutes."
  adb devices -l || true
  adb shell getprop || true
  exit 1
fi

# Wait for Package Manager after boot_completed to avoid an early install race.
package_ready=0
for attempt in $(seq 1 60); do
  if adb shell pm list packages >/dev/null 2>&1; then
    package_ready=1
    break
  fi
  echo "Waiting for Android Package Manager (${attempt}/60)..."
  sleep 2
done

if [[ "$package_ready" -ne 1 ]]; then
  echo "Android Package Manager did not become available."
  adb shell getprop sys.boot_completed || true
  exit 1
fi

echo "Android boot and Package Manager are ready; starting the Quran playback integration test."
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/quran_audio_test.dart

# The emulator starts with a clean log buffer; don't clear kernel buffers.
if adb logcat -d -t 5000 | grep -E 'FATAL EXCEPTION|Process: com\.adhkari\.adhkari, PID'; then
  echo "App crashed during emulator launch or Quran playback."
  exit 1
fi
