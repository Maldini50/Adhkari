#!/usr/bin/env bash
set -euo pipefail

adb wait-for-device

# ADB can become available before Android framework services are initialized.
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

# sys.boot_completed alone is not sufficient: on a slow software-rendered
# emulator, PackageManager and Settings providers may still be unavailable.
# 'pm list packages' can exit successfully during this partial-startup state,
# so explicitly wait for both framework services and cmd package readiness.
package_ready=0
for attempt in $(seq 1 180); do
  package_service="$(adb shell service check package 2>/dev/null | tr -d '\r' || true)"
  settings_service="$(adb shell service check settings 2>/dev/null | tr -d '\r' || true)"
  if [[ "$package_service" == *": found" ]] &&
     [[ "$settings_service" == *": found" ]] &&
     adb shell cmd package list packages >/dev/null 2>&1; then
    package_ready=1
    break
  fi
  echo "Waiting for Android PackageManager/Settings services (${attempt}/180): package='${package_service}', settings='${settings_service}'"
  sleep 5
done

if [[ "$package_ready" -ne 1 ]]; then
  echo "Android PackageManager and Settings services did not become ready."
  adb shell getprop sys.boot_completed || true
  adb shell service check package || true
  adb shell service check settings || true
  adb logcat -d -t 3000 | tail -n 200 || true
  exit 1
fi

# First install and launch the actual release artifact. flutter drive below
# separately builds the instrumented app used for the Quran playback test.
release_apk="build-output/app-release.apk"
if [[ ! -f "$release_apk" ]]; then
  echo "Release APK artifact was not found at $release_apk."
  find build-output -maxdepth 2 -type f -print || true
  exit 1
fi

echo "Installing the release APK on the Android 11 emulator."
adb install -r "$release_apk"
adb shell monkey -p com.adhkari.adhkari 1
sleep 15
if ! adb shell pidof com.adhkari.adhkari >/dev/null 2>&1; then
  echo "The release app process did not remain alive after launch."
  adb logcat -d -t 5000 | tail -n 250 || true
  exit 1
fi

echo "Release APK launch passed; starting the Quran playback integration test."
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/quran_audio_test.dart

# The emulator starts with a clean log buffer; don't clear kernel buffers.
if adb logcat -d -t 5000 | grep -E 'FATAL EXCEPTION|Process: com\.adhkari\.adhkari, PID'; then
  echo "App crashed during release launch or Quran playback."
  exit 1
fi
