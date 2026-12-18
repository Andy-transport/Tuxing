#!/bin/bash
# 途行 TrackGo (Tietong): bare swiftc build (no Xcode project), unsigned IPA.
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
echo "SDK:"; xcrun -sdk iphoneos --show-sdk-version
APP_DIR="build/Payload/Tietong.app"
rm -rf build artifacts
mkdir -p "$APP_DIR" artifacts
xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -parse-as-library \
  -module-name Tietong \
  -framework SwiftUI -framework UIKit -framework Foundation -framework PhotosUI -framework ImageIO -framework MapKit -framework CoreLocation \
  app/TietongApp.swift app/Models.swift app/OfflineData.swift app/Services.swift app/Cache.swift app/Views.swift app/RoutingViews.swift app/EmuIcons.swift app/PlanMapViews.swift app/StationCoords.swift app/StationMapViews.swift \
  -o "$APP_DIR/Tietong"
cp app/Info.plist "$APP_DIR/Info.plist"
python3 -c "import base64; open('build/Payload/Tietong.app/trains.json.gz','wb').write(base64.b64decode(open('app/trains.json.gz.b64').read()))"
test -f "$APP_DIR/trains.json.gz" || { echo "ERROR offline pack missing" >&2; exit 1; }
ls -lh "$APP_DIR/trains.json.gz"
cp -R app/en.lproj app/zh-Hans.lproj "$APP_DIR/"
plutil -lint "$APP_DIR/en.lproj/InfoPlist.strings" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings"
test -f "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR en.lproj missing" >&2; exit 1; }
test -f "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh-Hans.lproj missing" >&2; exit 1; }
grep -q TrackGo "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR TrackGo name missing" >&2; exit 1; }
grep -q "途行" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh name missing" >&2; exit 1; }
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" --sdk iphoneos app/LaunchScreen.storyboard
python3 - << 'PY'
import base64
pairs = [
    ("icon/icon-120.png.b64", "build/Payload/Tietong.app/AppIcon60x60@2x.png"),
    ("icon/icon-180.png.b64", "build/Payload/Tietong.app/AppIcon60x60@3x.png"),
    ("icon/icon-152.png.b64", "build/Payload/Tietong.app/AppIcon76x76@2x.png"),
    ("icon/icon-167.png.b64", "build/Payload/Tietong.app/AppIcon83.5x83.5@2x.png"),
    ("icon/icon-1024.png.b64", "build/Payload/Tietong.app/AppIcon1024.png"),
    ("icon/splash-288.png.b64", "build/Payload/Tietong.app/SplashIcon.png"),
]
for src, dst in pairs:
    open(dst, "wb").write(base64.b64decode(open(src).read()))
print("icons decoded")
PY
test -f "$APP_DIR/SplashIcon.png" || { echo "ERROR splash icon missing" >&2; exit 1; }
# Asset catalog app icon (App Store Connect requires Assets.car + CFBundleIconName)
rm -rf /tmp/Assets.xcassets
mkdir -p /tmp/Assets.xcassets/AppIcon.appiconset
cp "$APP_DIR/AppIcon60x60@2x.png" "$APP_DIR/AppIcon60x60@3x.png" "$APP_DIR/AppIcon76x76@2x.png" "$APP_DIR/AppIcon83.5x83.5@2x.png" "$APP_DIR/AppIcon1024.png" /tmp/Assets.xcassets/AppIcon.appiconset/
cat > /tmp/Assets.xcassets/AppIcon.appiconset/Contents.json <<'JSON'
{"images":[
{"filename":"AppIcon60x60@2x.png","idiom":"iphone","scale":"2x","size":"60x60"},
{"filename":"AppIcon60x60@3x.png","idiom":"iphone","scale":"3x","size":"60x60"},
{"filename":"AppIcon76x76@2x.png","idiom":"ipad","scale":"2x","size":"76x76"},
{"filename":"AppIcon83.5x83.5@2x.png","idiom":"ipad","scale":"2x","size":"83.5x83.5"},
{"filename":"AppIcon1024.png","idiom":"ios-marketing","scale":"1x","size":"1024x1024"}
],"info":{"author":"xcode","version":1}}
JSON
xcrun actool --compile "$APP_DIR" --platform iphoneos --minimum-deployment-target 16.0 --app-icon AppIcon --output-partial-info-plist /tmp/partial-info.plist /tmp/Assets.xcassets
test -f "$APP_DIR/Assets.car" || { echo "ERROR Assets.car missing" >&2; exit 1; }
test -f "$APP_DIR/Tietong" || { echo "ERROR binary missing" >&2; exit 1; }
file "$APP_DIR/Tietong"
plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
plutil -extract CFBundleDisplayName raw "$APP_DIR/Info.plist"
find "$APP_DIR" -type f | sort
cd build
zip -qr "../artifacts/Tuxing-1.0.0-unsigned.ipa" Payload
cd ..
ls -lh artifacts/Tuxing-1.0.0-unsigned.ipa
unzip -l artifacts/Tuxing-1.0.0-unsigned.ipa
echo "OK Tietong IPA built"
