# Disk Space Test Utility

Cross-platform utility to create dummy files for testing disk space monitoring alerts.

## Project Structure

```
DiskSpaceTester/
├── README.md
├── CLAUDE.md
├── macOS/
│   ├── main.swift              # Source code
│   ├── AppIcon.icns            # App icon
│   ├── Info.plist              # App bundle config
│   ├── dmg-background.png      # DMG background image
│   ├── dmg-DS_Store            # DMG icon positions
│   └── Disk Space Tester.dmg   # Distribution DMG
├── Windows/
│   ├── DiskSpaceTester.ps1     # Source code
│   └── DiskSpaceTester.ico     # App icon
└── Assets/
    └── DiskSpaceTester.svg     # Source icon (vector)
```

## Windows (v2.0)

### Run
```powershell
powershell -ExecutionPolicy Bypass -File DiskSpaceTester.ps1
```

### Compile to EXE
```powershell
Install-Module -Name ps2exe -Scope CurrentUser
Invoke-PS2EXE -InputFile "DiskSpaceTester.ps1" -OutputFile "DiskSpaceTester.exe" -requireAdmin -noConsole -iconFile "DiskSpaceTester.ico" -title "Disk Space Test Utility" -company "Pro" -version "2.0.0.0"
```

- Uses `fsutil` for instant real disk allocation
- Test files location: `C:\DiskSpaceTest\`

## macOS (v2.0)

### Compile Universal Binary
```bash
cd macOS

# Use Xcode toolchain directly (avoids SDK conflicts)
SWIFTC="/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
SDK="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"

# Compile for both architectures
"$SWIFTC" main.swift -o DiskSpaceTester_arm64 -framework Cocoa -target arm64-apple-macos15.0 -sdk "$SDK"
"$SWIFTC" main.swift -o DiskSpaceTester_x86_64 -framework Cocoa -target x86_64-apple-macos15.0 -sdk "$SDK"

# Create universal binary
lipo -create DiskSpaceTester_arm64 DiskSpaceTester_x86_64 -output DiskSpaceTester

# Clean up
rm DiskSpaceTester_arm64 DiskSpaceTester_x86_64
```

### Build App Bundle
```bash
cd macOS

# Create bundle structure
mkdir -p "Disk Space Tester.app/Contents/MacOS"
mkdir -p "Disk Space Tester.app/Contents/Resources"

# Copy files
cp DiskSpaceTester "Disk Space Tester.app/Contents/MacOS/"
cp Info.plist "Disk Space Tester.app/Contents/"
cp AppIcon.icns "Disk Space Tester.app/Contents/Resources/"
echo "APPL????" > "Disk Space Tester.app/Contents/PkgInfo"

# Ad-hoc sign
codesign --force --deep --sign - "Disk Space Tester.app"
```

### Build DMG (with custom background)
**IMPORTANT:** Always use `dmg-background.png` and `dmg-DS_Store` for consistent appearance!

```bash
cd macOS

# Create temp read-write DMG
hdiutil create -size 50m -fs HFS+ -volname "Disk Space Tester" temp_rw.dmg
hdiutil attach temp_rw.dmg -mountpoint /Volumes/DSTempMount

# Copy app and create Applications symlink
cp -R "Disk Space Tester.app" /Volumes/DSTempMount/
ln -s /Applications /Volumes/DSTempMount/Applications

# Add background and icon positions
mkdir -p /Volumes/DSTempMount/.background
cp dmg-background.png /Volumes/DSTempMount/.background/background.png
cp dmg-DS_Store /Volumes/DSTempMount/.DS_Store

# Finalize
hdiutil detach /Volumes/DSTempMount
rm -f "Disk Space Tester.dmg"
hdiutil convert temp_rw.dmg -format UDZO -o "Disk Space Tester.dmg"
rm temp_rw.dmg
```

- Universal binary (arm64 + x86_64)
- Minimum macOS: 15.0 (Sequoia)
- Performance: ~500 MB/sec
- Test files location: `~/DiskSpaceTest/`

## Features (Both Platforms)

### UI
- Dark theme, compact 3-card layout
- Interactive gradient slider bar (green → yellow → red)
- Stats: Total | Used | Free
- Preset sizes (1-100 GB) or custom GB input
- GB suffix lights up when typing custom value
- Smart button states with hover effects
- Save logs functionality
- Refresh clears all inputs

### File Creation Methods
1. **Preset Size** - Select from dropdown
2. **Custom Size** - Type number + Enter
3. **Slider** - Drag to set target usage

### macOS-specific
- Progress shows actual remaining space counting down
- Comparison line: Free vs Available (incl. purgeable)

### Windows-specific
- Double-buffered gradient bar
- Auto-requests admin elevation (UAC)

## Distribution Notes

### macOS
- **Ad-hoc signed:** Right-click → Open on first launch
- **Gatekeeper bypass:** `xattr -cr "Disk Space Tester.app"`
- **Full trust:** Requires Apple Developer ID + notarization

### Windows
- EXE auto-prompts for admin rights via manifest

## Version History

### v2.0 (Current)
- Interactive gradient slider bar
- Consolidated 3-card layout
- Custom size field with GB suffix
- Hover effects and button states
- Save logs functionality
- Refresh clears inputs

### v1.0
- Initial release
- Preset sizes only
- Dark theme UI
