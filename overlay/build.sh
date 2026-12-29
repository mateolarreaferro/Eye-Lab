#!/bin/bash
# Builds "Eye Lab Overlay.app" (the whole-screen filter app) into ../build/.
set -euo pipefail
cd "$(dirname "$0")"
APP="../build/Eye Lab Overlay.app"
BIN="$APP/Contents/MacOS/EyeLabOverlay"
SOURCES="main.swift Controls.swift"
LOGO="../web/src/assets/project-prakash-logo.svg"
# Skip when up to date: re-signing makes macOS ask for screen-recording permission again.
if [ -f "$BIN" ] && [ "${1:-}" != "--force" ]; then
	fresh=1
	for f in $SOURCES Info.plist Resources/* "$LOGO"; do
		[ "$BIN" -nt "$f" ] || fresh=0
	done
	if [ "$fresh" = 1 ]; then
		echo "Overlay up to date: $APP"
		exit 0
	fi
fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
# Figtree (the website's typeface), the app icon and the Project Prakash logo.
cp Resources/* "$LOGO" "$APP/Contents/Resources/"
TMP="$(mktemp -d)"
for arch in arm64 x86_64; do
	xcrun swiftc -O -target "$arch-apple-macos14.0" $SOURCES -o "$TMP/EyeLabOverlay-$arch" \
		-framework AppKit -framework SwiftUI -framework ScreenCaptureKit -framework Metal \
		-framework MetalPerformanceShaders -framework CoreMedia -framework CoreVideo -framework QuartzCore -framework Network
done
lipo -create "$TMP/EyeLabOverlay-arm64" "$TMP/EyeLabOverlay-x86_64" -output "$BIN"
rm -rf "$TMP"
codesign --force --sign - --identifier com.mateolarrea.eyelab.overlay "$APP"
echo "Built $APP"
