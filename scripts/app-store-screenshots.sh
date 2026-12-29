#!/bin/bash
# Takes the App Store screenshots: runs the app with its sample library in the
# Simulator, captures each screen, and adds the captions.
# Output: docs/app-store/screenshots/, 1320 x 2868, for the large Dynamic Island iPhones, and
# docs/app-store/screenshots-medium/, 1206 x 2622, for the medium ones.
set -euo pipefail
cd "$(dirname "$0")/.."

device="iPhone 18 Pro Max"
udid=$(xcrun simctl list devices "iOS 27.0" | grep -F "$device (" | grep -oE '[0-9A-F-]{36}' | head -1)
[ -n "$udid" ] || { echo "No iOS 27.0 simulator named $device" >&2; exit 1; }

work=$(mktemp -d)
trap 'xcrun simctl status_bar "$udid" clear || true; rm -rf "$work"' EXIT

xcrun simctl bootstatus "$udid" -b > /dev/null
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100

TEST_RUNNER_CAPTURE_SCREENSHOTS=1 xcodebuild test -quiet -project Scan.xcodeproj -scheme Scan \
    -destination "id=$udid" -parallel-testing-enabled NO \
    -only-testing:ScanUITests/ScreenshotTests -resultBundlePath "$work/result.xcresult"
xcrun xcresulttool export attachments --path "$work/result.xcresult" --output-path "$work/raw"

swift scripts/caption-screenshots.swift "$work/raw" docs/app-store/screenshots docs/app-store/screenshots-medium
