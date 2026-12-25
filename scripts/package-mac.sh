set -eu
version=$(cat VERSION)
app=.build/PetCursor.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Artwork/Cat.icns "$app/Contents/Resources/Cat.icns"
cp .build/release/PetCursor "$app/Contents/MacOS/PetCursor"
ditto .build/release/PetCursor_PetCursor.bundle "$app/Contents/Resources/PetCursor_PetCursor.bundle"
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
frames="$app/Contents/Resources/PetCursor_PetCursor.bundle"
if [ -d "$frames/Contents/Resources" ]; then frames="$frames/Contents/Resources"; fi
frames="$frames/Sprites/OriginalPets"
if [ -n "${PET_FRAMES:-}" ]; then
    cp "$PET_FRAMES"/*.plist "$frames/"
fi
test "$(find "$frames" -name '*.plist' | wc -l)" -eq 1280
codesign --force --sign - "$app"
codesign --verify --strict "$app"

ditto -c -k --keepParent "$app" .build/PetCursor-macOS.zip
