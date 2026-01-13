# Disk Space Tester

A cross-platform utility to create dummy files for testing disk space monitoring and alerts.

![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Windows-blue)
![Version](https://img.shields.io/badge/version-2.0-green)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

## Features

- **Interactive slider bar** - Drag to set target disk usage with visual gradient (green → yellow → red)
- **Multiple input methods** - Preset sizes, custom GB input, or slider-based targeting
- **Real-time feedback** - See remaining space update as files are created
- **Dark theme UI** - Clean, compact 3-card layout
- **Smart button states** - Visual feedback with hover effects and glow

## Download

### macOS
Download `Disk Space Tester.dmg` from [Releases](../../releases)
- Universal Binary (Apple Silicon + Intel)
- Requires macOS 15.0 (Sequoia) or later

### Windows
Download `DiskSpaceTester.exe` from [Releases](../../releases)
- Requires Administrator privileges
- Windows 10/11

## Screenshots

*Coming soon*

## Usage

1. **Select a size** using one of three methods:
   - Choose from preset dropdown (1, 5, 10, 25, 50, 100 GB)
   - Type a custom value in the GB field
   - Drag the slider to set target disk usage

2. **Click Create File** (or press Enter in custom field)

3. **Monitor progress** - The slider bar lights up as the file is written (macOS) or completes instantly (Windows)

4. **Delete files** when done testing using Delete Selected or Delete All

## Test File Locations

| Platform | Location |
|----------|----------|
| macOS | `~/DiskSpaceTest/` |
| Windows | `C:\DiskSpaceTest\` |

## Building from Source

See [CLAUDE.md](CLAUDE.md) for detailed build instructions.

### Quick Start - macOS
```bash
cd macOS
swiftc main.swift -o DiskSpaceTester -framework Cocoa -target arm64-apple-macos15.0
```

### Quick Start - Windows
```powershell
powershell -ExecutionPolicy Bypass -File Windows\DiskSpaceTester.ps1
```

## How It Works

### macOS
Writes data in 50MB chunks with progress visualization. Performance ~500 MB/sec.

### Windows
Uses `fsutil file createnew` + `fsutil file setvaliddata` for instant allocation of real disk blocks (not sparse files).

## License

MIT License - See [LICENSE](LICENSE) for details.

## Contributing

Pull requests welcome! Please read the [CLAUDE.md](CLAUDE.md) for project structure and build details.
