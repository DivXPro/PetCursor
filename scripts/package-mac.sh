set -eu
version=$(cat VERSION)
# Build each slice separately so SwiftPM keeps its normal resource bundle layout.
for arch in arm64 x86_64; do
    swift build -c release --arch "$arch"
done
arm=$(swift build -c release --arch arm64 --show-bin-path)
intel=$(swift build -c release --arch x86_64 --show-bin-path)
dest=.build/PetCursor.app
stage=$(mktemp -d .build/package.XXXXXX)
app="$stage/PetCursor.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Artwork/Cat.icns "$app/Contents/Resources/Cat.icns"
exe="$app/Contents/MacOS/PetCursor"
lipo -create "$arm/PetCursor" "$intel/PetCursor" -output "$exe"
lipo "$exe" -verify_arch arm64 x86_64
ditto "$arm/PetCursor_PetCursor.bundle" "$app/Contents/Resources/PetCursor_PetCursor.bundle"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>PetCursor</string>
<key>CFBundleIdentifier</key><string>local.petcursor.preview</string>
<key>CFBundleIconFile</key><string>Cat.icns</string>
<key>CFBundleName</key><string>PetCursor</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -replace CFBundleVersion -string "$version" "$app/Contents/Info.plist"
plutil -insert CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --all-architectures --strict "$app"

ditto -c -k --keepParent "$app" "$stage/PetCursor-macOS.zip"
if [ -e "$dest" ]; then mv "$dest" "$stage/previous.app"; fi
mv "$app" "$dest"
mv "$stage/PetCursor-macOS.zip" .build/PetCursor-macOS.zip
rm -rf "$stage"
