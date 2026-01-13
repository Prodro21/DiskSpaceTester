import Cocoa
import UniformTypeIdentifiers

// MARK: - Configuration
let testFilesDirectory = NSHomeDirectory() + "/DiskSpaceTest"
let fm = FileManager.default

// MARK: - Colors
extension NSColor {
    static let bgDark = NSColor(red: 18/255, green: 18/255, blue: 24/255, alpha: 1)
    static let bgCard = NSColor(red: 28/255, green: 28/255, blue: 36/255, alpha: 1)
    static let bgInput = NSColor(red: 38/255, green: 38/255, blue: 48/255, alpha: 1)
    static let textPrimary = NSColor(red: 228/255, green: 228/255, blue: 231/255, alpha: 1)
    static let textSecondary = NSColor(red: 113/255, green: 113/255, blue: 122/255, alpha: 1)
    static let accentBlue = NSColor(red: 96/255, green: 165/255, blue: 250/255, alpha: 1)
    static let accentGreen = NSColor(red: 74/255, green: 222/255, blue: 128/255, alpha: 1)
    static let accentRed = NSColor(red: 248/255, green: 113/255, blue: 113/255, alpha: 1)
    static let accentPurple = NSColor(red: 139/255, green: 92/255, blue: 246/255, alpha: 1)
}

// MARK: - Helper Functions
func formatBytes(_ bytes: Int64) -> String {
    // Use decimal units to match Finder - no decimals for main display
    let tb = Double(bytes) / 1_000_000_000_000
    if tb >= 1 {
        return String(format: "%.1f TB", tb)
    }
    let gb = Double(bytes) / 1_000_000_000
    if gb >= 1 {
        return String(format: "%.0f GB", gb)
    }
    let mb = Double(bytes) / 1_000_000
    return String(format: "%.0f MB", mb)
}

func formatBytesDetailed(_ bytes: Int64) -> String {
    // 2 decimal places for detailed comparison view
    let tb = Double(bytes) / 1_000_000_000_000
    if tb >= 1 {
        return String(format: "%.2f TB", tb)
    }
    let gb = Double(bytes) / 1_000_000_000
    if gb >= 1 {
        return String(format: "%.2f GB", gb)
    }
    let mb = Double(bytes) / 1_000_000
    return String(format: "%.0f MB", mb)
}

func getDiskInfo() -> (free: Int64, used: Int64, total: Int64, available: Int64) {
    do {
        let homePath = NSHomeDirectory()
        let attrs = try fm.attributesOfFileSystem(forPath: homePath)
        let free = attrs[.systemFreeSize] as? Int64 ?? 0
        let total = attrs[.systemSize] as? Int64 ?? 0
        let used = total - free

        // Get available space (includes purgeable) - what Finder shows
        // Use volumeAvailableCapacityForImportantUsage which matches Finder's "Available"
        var available = free
        let url = URL(fileURLWithPath: homePath)
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let avail = values.volumeAvailableCapacityForImportantUsage {
            available = avail
        }

        return (free, used, total, available)
    } catch {
        return (0, 0, 0, 0)
    }
}

func getTestFiles() -> [(name: String, size: Int64)] {
    var files: [(String, Int64)] = []
    if let contents = try? fm.contentsOfDirectory(atPath: testFilesDirectory) {
        for file in contents {
            let path = testFilesDirectory + "/" + file
            if let attrs = try? fm.attributesOfItem(atPath: path) {
                let size = attrs[.size] as? Int64 ?? 0
                files.append((file, size))
            }
        }
    }
    return files
}

func parseSize(_ input: String) -> Int64? {
    let trimmed = input.trimmingCharacters(in: .whitespaces).uppercased()
    if trimmed.isEmpty { return nil }

    // Try to parse formats like "15 GB", "500MB", "1.5 TB", "2048"
    let pattern = #"^([\d.]+)\s*(TB|GB|MB|KB|B)?$"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
          let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) else {
        return nil
    }

    guard let numberRange = Range(match.range(at: 1), in: trimmed),
          let number = Double(trimmed[numberRange]) else {
        return nil
    }

    var multiplier: Double = 1_000_000_000 // Default to GB
    if let unitRange = Range(match.range(at: 2), in: trimmed) {
        let unit = String(trimmed[unitRange])
        switch unit {
        case "TB": multiplier = 1_000_000_000_000
        case "GB": multiplier = 1_000_000_000
        case "MB": multiplier = 1_000_000
        case "KB": multiplier = 1_000
        case "B": multiplier = 1
        default: break
        }
    }

    return Int64(number * multiplier)
}


// MARK: - Card View
class CardView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.bgCard.cgColor
        layer?.cornerRadius = 12
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Hover Button
class HoverButton: NSButton {
    var normalBgColor: NSColor = .bgInput
    var hoverBgColor: NSColor = .bgInput
    var normalBorderColor: NSColor = .textSecondary
    var hoverBorderColor: NSColor = .textPrimary
    var normalTextColor: NSColor = .textSecondary
    var hoverTextColor: NSColor = .textPrimary
    var trackingArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        trackingArea = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow], owner: self, userInfo: nil)
        addTrackingArea(trackingArea!)
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = hoverBgColor.cgColor
        layer?.borderColor = hoverBorderColor.cgColor
        attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: hoverTextColor, .font: NSFont.systemFont(ofSize: 11)])
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = normalBgColor.cgColor
        layer?.borderColor = normalBorderColor.cgColor
        attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: normalTextColor, .font: NSFont.systemFont(ofSize: 11)])
    }
}

// MARK: - Main Window Controller
class DiskTesterWindow: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {

    var freeLabel: NSTextField!
    var usedLabel: NSTextField!
    var totalLabel: NSTextField!
    var comparisonLabel: NSTextField!
    var sizePopup: NSPopUpButton!
    var customSizeField: NSTextField!
    var targetSlider: NSSlider!
    var sliderUsedBar: NSView!
    var sliderTargetBar: NSView!
    var sliderBgView: NSView!  // Reference for dimming
    var fileNameField: NSTextField!
    var fileListView: NSScrollView!
    var fileTable: NSTableView!
    var currentFiles: [(name: String, size: Int64)] = []
    var logView: NSScrollView!
    var logText: NSTextView!
    var deleteSelectedBtn: NSButton!
    var deleteAllBtn: HoverButton!
    var openFolderBtn: HoverButton!
    var createBtn: NSButton!
    var creationProgressBar: NSProgressIndicator!  // Keep for reference but won't use visually
    var creationTargetPercent: Double = 0  // Target percentage when creating file
    var refreshBtn: NSButton!
    var gbSuffixLabel: NSTextField!
    var fileCounter = 1
    var isCreatingFile = false
    var shouldCancelCreation = false
    var isEditingCustomField = false  // Prevent cascade when updating popup
    var isUpdatingFromPreset = false  // Prevent slider from clearing preset
    
    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 510),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Disk Space Tester"
        window.center()
        window.backgroundColor = NSColor.bgDark
        
        self.init(window: window)
        setupUI()
        updateDiskDisplay()
        updateFileList()
        updateSliderPreview()  // Show initial preview based on default preset
        log("Disk Space Test Utility started")
        log("Test files directory: \(testFilesDirectory)")
    }
    
    func setupUI() {
        guard let contentView = window?.contentView else { return }

        // Start cards with 20px padding from top (matching left/right)
        var y = 500

        // Consolidated Disk Usage + Create File Card
        y -= 175
        let mainCard = CardView(frame: NSRect(x: 20, y: y, width: 540, height: 165))
        contentView.addSubview(mainCard)

        // Small refresh icon button in top right - no blue highlight
        refreshBtn = NSButton(frame: NSRect(x: 505, y: 135, width: 24, height: 24))
        refreshBtn.bezelStyle = .inline
        refreshBtn.isBordered = false
        refreshBtn.wantsLayer = true
        refreshBtn.title = ""
        refreshBtn.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: "Refresh")
        refreshBtn.contentTintColor = NSColor.textSecondary
        refreshBtn.target = self
        refreshBtn.action = #selector(refreshClicked)
        refreshBtn.focusRingType = .none
        (refreshBtn.cell as? NSButtonCell)?.highlightsBy = []
        mainCard.addSubview(refreshBtn)

        // Slider bar at top
        sliderBgView = NSView(frame: NSRect(x: 15, y: 130, width: 480, height: 14))
        sliderBgView.wantsLayer = true
        sliderBgView.layer?.backgroundColor = NSColor(red: 40/255, green: 40/255, blue: 48/255, alpha: 1).cgColor
        sliderBgView.layer?.cornerRadius = 4
        mainCard.addSubview(sliderBgView)

        // Used space bar with gradient
        sliderUsedBar = NSView(frame: NSRect(x: 0, y: 0, width: 0, height: 14))
        sliderUsedBar.wantsLayer = true
        let usedGradient = CAGradientLayer()
        usedGradient.frame = CGRect(x: 0, y: 0, width: 480, height: 14)
        usedGradient.colors = [
            NSColor(red: 80/255, green: 160/255, blue: 100/255, alpha: 1).cgColor,   // Softer green
            NSColor(red: 180/255, green: 160/255, blue: 80/255, alpha: 1).cgColor,   // Softer yellow
            NSColor(red: 180/255, green: 100/255, blue: 100/255, alpha: 1).cgColor   // Softer red
        ]
        usedGradient.locations = [0.0, 0.6, 1.0]
        usedGradient.startPoint = CGPoint(x: 0, y: 0.5)
        usedGradient.endPoint = CGPoint(x: 1, y: 0.5)
        usedGradient.cornerRadius = 4
        sliderUsedBar.layer?.addSublayer(usedGradient)
        sliderUsedBar.layer?.cornerRadius = 4
        sliderUsedBar.layer?.masksToBounds = true
        sliderBgView.addSubview(sliderUsedBar)

        // Target bar - only round right corners so it extends the used bar seamlessly
        sliderTargetBar = NSView(frame: NSRect(x: 0, y: 0, width: 0, height: 14))
        sliderTargetBar.wantsLayer = true
        let targetGradient = CAGradientLayer()
        targetGradient.frame = CGRect(x: 0, y: 0, width: 480, height: 14)
        targetGradient.colors = [
            NSColor(red: 80/255, green: 160/255, blue: 100/255, alpha: 0.4).cgColor,
            NSColor(red: 180/255, green: 160/255, blue: 80/255, alpha: 0.4).cgColor,
            NSColor(red: 180/255, green: 100/255, blue: 100/255, alpha: 0.4).cgColor
        ]
        targetGradient.locations = [0.0, 0.6, 1.0]
        targetGradient.startPoint = CGPoint(x: 0, y: 0.5)
        targetGradient.endPoint = CGPoint(x: 1, y: 0.5)
        sliderTargetBar.layer?.addSublayer(targetGradient)
        sliderTargetBar.layer?.cornerRadius = 4
        sliderTargetBar.layer?.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]  // Only right corners
        sliderTargetBar.layer?.masksToBounds = true
        sliderBgView.addSubview(sliderTargetBar)

        // Invisible slider for interaction
        targetSlider = NSSlider(frame: NSRect(x: 15, y: 126, width: 480, height: 22))
        targetSlider.minValue = 0
        targetSlider.maxValue = 100
        targetSlider.doubleValue = 0
        targetSlider.target = self
        targetSlider.action = #selector(sliderChanged)
        targetSlider.isContinuous = true
        targetSlider.alphaValue = 0
        mainCard.addSubview(targetSlider)

        // Compact stats row - Total | Used | Free (reordered)
        totalLabel = createLabel("-- Total", size: 12, bold: false, color: .textSecondary)
        totalLabel.frame = NSRect(x: 15, y: 105, width: 120, height: 18)
        mainCard.addSubview(totalLabel)

        usedLabel = createLabel("-- Used", size: 12, bold: false, color: .textSecondary)
        usedLabel.frame = NSRect(x: 140, y: 105, width: 120, height: 18)
        mainCard.addSubview(usedLabel)

        freeLabel = createLabel("-- Free", size: 12, bold: false, color: .textSecondary)
        freeLabel.frame = NSRect(x: 265, y: 105, width: 220, height: 18)
        mainCard.addSubview(freeLabel)

        // Divider line
        let divider = NSView(frame: NSRect(x: 15, y: 95, width: 510, height: 1))
        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor(red: 50/255, green: 50/255, blue: 60/255, alpha: 1).cgColor
        mainCard.addSubview(divider)

        // Create controls row
        let sizeLabel = createLabel("Size", size: 11, color: .textSecondary)
        sizeLabel.frame = NSRect(x: 15, y: 65, width: 40, height: 16)
        mainCard.addSubview(sizeLabel)

        sizePopup = NSPopUpButton(frame: NSRect(x: 15, y: 35, width: 90, height: 28))
        sizePopup.addItems(withTitles: ["Select", "1 GB", "5 GB", "10 GB", "25 GB", "50 GB", "100 GB"])
        sizePopup.target = self
        sizePopup.action = #selector(presetSizeChanged)
        mainCard.addSubview(sizePopup)

        let customLabel = createLabel("Custom", size: 11, color: .textSecondary)
        customLabel.frame = NSRect(x: 115, y: 65, width: 60, height: 16)
        mainCard.addSubview(customLabel)

        // Custom size field with fixed "GB" suffix
        customSizeField = NSTextField(frame: NSRect(x: 115, y: 35, width: 60, height: 28))
        customSizeField.placeholderString = "0"
        customSizeField.backgroundColor = NSColor.bgInput
        customSizeField.textColor = NSColor.textPrimary
        customSizeField.isBordered = true
        customSizeField.bezelStyle = .roundedBezel
        customSizeField.alignment = .right
        customSizeField.delegate = self  // For real-time updates
        customSizeField.target = self
        customSizeField.action = #selector(createFileClicked)  // Enter triggers create
        mainCard.addSubview(customSizeField)

        gbSuffixLabel = createLabel("GB", size: 12, bold: false, color: .textSecondary)
        gbSuffixLabel.frame = NSRect(x: 178, y: 40, width: 25, height: 18)
        mainCard.addSubview(gbSuffixLabel)

        let nameLabel = createLabel("File Name", size: 11, color: .textSecondary)
        nameLabel.frame = NSRect(x: 220, y: 65, width: 80, height: 16)
        mainCard.addSubview(nameLabel)

        fileNameField = NSTextField(frame: NSRect(x: 220, y: 35, width: 170, height: 28))
        fileNameField.stringValue = "testfile_001.dat"
        fileNameField.backgroundColor = NSColor.bgInput
        fileNameField.textColor = NSColor.textPrimary
        fileNameField.isBordered = true
        fileNameField.bezelStyle = .roundedBezel
        mainCard.addSubview(fileNameField)

        createBtn = createButton("Create File", action: #selector(createFileClicked))
        createBtn.frame = NSRect(x: 405, y: 33, width: 120, height: 32)
        createBtn.bezelStyle = .rounded
        createBtn.isBordered = false
        createBtn.wantsLayer = true
        createBtn.layer?.backgroundColor = NSColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 0.3).cgColor  // Start dimmed
        createBtn.layer?.cornerRadius = 6
        createBtn.attributedTitle = NSAttributedString(string: "Create File", attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.5), .font: NSFont.boldSystemFont(ofSize: 12)])
        mainCard.addSubview(createBtn)

        // Comparison label at bottom
        comparisonLabel = createLabel("Free: -- | Available (incl. purgeable): --", size: 10, color: .textSecondary)
        comparisonLabel.frame = NSRect(x: 15, y: 10, width: 510, height: 14)
        mainCard.addSubview(comparisonLabel)

        // Progress tracking (internal)
        creationProgressBar = NSProgressIndicator()
        creationProgressBar.minValue = 0
        creationProgressBar.maxValue = 100

        // Files List Card
        y -= 175
        let filesCard = CardView(frame: NSRect(x: 20, y: y, width: 540, height: 165))
        contentView.addSubview(filesCard)
        
        let filesTitle = createLabel("CREATED TEST FILES", size: 9, color: .textSecondary)
        filesTitle.frame = NSRect(x: 15, y: 137, width: 200, height: 16)
        filesCard.addSubview(filesTitle)
        
        fileListView = NSScrollView(frame: NSRect(x: 15, y: 45, width: 510, height: 88))
        fileTable = NSTableView(frame: fileListView.bounds)
        fileTable.backgroundColor = NSColor.bgInput
        fileTable.rowHeight = 20
        fileTable.dataSource = self
        fileTable.delegate = self
        fileTable.headerView = nil
        fileTable.allowsMultipleSelection = false

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("FileColumn"))
        column.width = 490
        fileTable.addTableColumn(column)

        fileListView.documentView = fileTable
        fileListView.hasVerticalScroller = true
        fileListView.borderType = .lineBorder
        fileListView.drawsBackground = true
        fileListView.backgroundColor = NSColor.bgInput
        filesCard.addSubview(fileListView)
        
        deleteSelectedBtn = createButton("Delete Selected", action: #selector(deleteSelectedClicked))
        deleteSelectedBtn.frame = NSRect(x: 15, y: 8, width: 120, height: 28)
        deleteSelectedBtn.bezelStyle = .rounded
        deleteSelectedBtn.isBordered = false
        deleteSelectedBtn.wantsLayer = true
        deleteSelectedBtn.layer?.backgroundColor = NSColor.bgInput.cgColor
        deleteSelectedBtn.layer?.cornerRadius = 4
        deleteSelectedBtn.layer?.borderWidth = 1
        deleteSelectedBtn.layer?.borderColor = NSColor.textSecondary.cgColor  // Start dimmed
        deleteSelectedBtn.attributedTitle = NSAttributedString(string: "Delete Selected", attributes: [.foregroundColor: NSColor.textSecondary, .font: NSFont.systemFont(ofSize: 11)])
        filesCard.addSubview(deleteSelectedBtn)
        
        deleteAllBtn = HoverButton(frame: NSRect(x: 145, y: 8, width: 100, height: 28))
        deleteAllBtn.title = "Delete All"
        deleteAllBtn.target = self
        deleteAllBtn.action = #selector(deleteAllClicked)
        deleteAllBtn.bezelStyle = .rounded
        deleteAllBtn.isBordered = false
        deleteAllBtn.wantsLayer = true
        deleteAllBtn.layer?.cornerRadius = 4
        deleteAllBtn.layer?.borderWidth = 1
        // Normal state: subtle red
        deleteAllBtn.normalBgColor = NSColor.bgInput
        deleteAllBtn.normalBorderColor = NSColor.accentRed.withAlphaComponent(0.5)
        deleteAllBtn.normalTextColor = NSColor.accentRed.withAlphaComponent(0.7)
        // Hover state: bright red with glow
        deleteAllBtn.hoverBgColor = NSColor(red: 60/255, green: 30/255, blue: 30/255, alpha: 1)
        deleteAllBtn.hoverBorderColor = NSColor.accentRed
        deleteAllBtn.hoverTextColor = NSColor.accentRed
        // Set initial state
        deleteAllBtn.layer?.backgroundColor = deleteAllBtn.normalBgColor.cgColor
        deleteAllBtn.layer?.borderColor = deleteAllBtn.normalBorderColor.cgColor
        deleteAllBtn.attributedTitle = NSAttributedString(string: "Delete All", attributes: [.foregroundColor: deleteAllBtn.normalTextColor, .font: NSFont.systemFont(ofSize: 11)])
        filesCard.addSubview(deleteAllBtn)
        
        openFolderBtn = HoverButton(frame: NSRect(x: 425, y: 8, width: 100, height: 28))
        openFolderBtn.title = "Open Folder"
        openFolderBtn.target = self
        openFolderBtn.action = #selector(openFolderClicked)
        openFolderBtn.bezelStyle = .rounded
        openFolderBtn.isBordered = false
        openFolderBtn.wantsLayer = true
        openFolderBtn.layer?.cornerRadius = 4
        openFolderBtn.layer?.borderWidth = 1
        // Normal state: grey
        openFolderBtn.normalBgColor = NSColor.bgInput
        openFolderBtn.normalBorderColor = NSColor.textSecondary
        openFolderBtn.normalTextColor = NSColor.textSecondary
        // Hover state: light up white
        openFolderBtn.hoverBgColor = NSColor(red: 50/255, green: 50/255, blue: 60/255, alpha: 1)
        openFolderBtn.hoverBorderColor = NSColor.textPrimary
        openFolderBtn.hoverTextColor = NSColor.textPrimary
        // Set initial state
        openFolderBtn.layer?.backgroundColor = openFolderBtn.normalBgColor.cgColor
        openFolderBtn.layer?.borderColor = openFolderBtn.normalBorderColor.cgColor
        openFolderBtn.attributedTitle = NSAttributedString(string: "Open Folder", attributes: [.foregroundColor: openFolderBtn.normalTextColor, .font: NSFont.systemFont(ofSize: 11)])
        filesCard.addSubview(openFolderBtn)
        
        // Log Card
        y -= 130
        let logCard = CardView(frame: NSRect(x: 20, y: y, width: 540, height: 120))
        contentView.addSubview(logCard)

        let logTitle = createLabel("LOG", size: 9, color: .textSecondary)
        logTitle.frame = NSRect(x: 15, y: 92, width: 200, height: 16)
        logCard.addSubview(logTitle)

        // Save Logs button with hover effect (matching Open Folder style)
        let saveLogsBtn = HoverButton(frame: NSRect(x: 445, y: 92, width: 80, height: 24))
        saveLogsBtn.title = "Save"
        saveLogsBtn.target = self
        saveLogsBtn.action = #selector(saveLogsClicked)
        saveLogsBtn.bezelStyle = .rounded
        saveLogsBtn.isBordered = false
        saveLogsBtn.wantsLayer = true
        saveLogsBtn.layer?.cornerRadius = 4
        saveLogsBtn.layer?.borderWidth = 1
        saveLogsBtn.normalBgColor = NSColor.bgInput
        saveLogsBtn.normalBorderColor = NSColor.textSecondary
        saveLogsBtn.normalTextColor = NSColor.textSecondary
        saveLogsBtn.hoverBgColor = NSColor(red: 50/255, green: 50/255, blue: 60/255, alpha: 1)
        saveLogsBtn.hoverBorderColor = NSColor.textPrimary
        saveLogsBtn.hoverTextColor = NSColor.textPrimary
        saveLogsBtn.layer?.backgroundColor = saveLogsBtn.normalBgColor.cgColor
        saveLogsBtn.layer?.borderColor = saveLogsBtn.normalBorderColor.cgColor
        saveLogsBtn.attributedTitle = NSAttributedString(string: "Save", attributes: [.foregroundColor: saveLogsBtn.normalTextColor, .font: NSFont.systemFont(ofSize: 11)])
        logCard.addSubview(saveLogsBtn)

        logView = NSScrollView(frame: NSRect(x: 15, y: 10, width: 510, height: 72))
        logText = NSTextView(frame: logView.bounds)
        logText.isEditable = false
        logText.backgroundColor = NSColor(red: 15/255, green: 15/255, blue: 20/255, alpha: 1)
        logText.textColor = NSColor.textSecondary
        logText.font = NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
        logView.documentView = logText
        logView.hasVerticalScroller = true
        logView.borderType = .lineBorder
        logCard.addSubview(logView)
    }
    
    func createLabel(_ text: String, size: CGFloat, bold: Bool = false, color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        label.textColor = color
        label.backgroundColor = .clear
        label.isBezeled = false
        label.isEditable = false
        return label
    }

    func setCreateButtonEnabled(_ enabled: Bool) {
        if enabled {
            createBtn.layer?.backgroundColor = NSColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1).cgColor
            createBtn.attributedTitle = NSAttributedString(string: "Create File", attributes: [.foregroundColor: NSColor.white, .font: NSFont.boldSystemFont(ofSize: 12)])
        } else {
            createBtn.layer?.backgroundColor = NSColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 0.3).cgColor
            createBtn.attributedTitle = NSAttributedString(string: "Create File", attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.5), .font: NSFont.boldSystemFont(ofSize: 12)])
        }
    }

    func updateDeleteSelectedButton() {
        let hasSelection = fileTable.selectedRow >= 0 && !currentFiles.isEmpty
        if hasSelection {
            deleteSelectedBtn.layer?.backgroundColor = NSColor(red: 60/255, green: 30/255, blue: 30/255, alpha: 1).cgColor
            deleteSelectedBtn.layer?.borderColor = NSColor.accentRed.cgColor
            deleteSelectedBtn.attributedTitle = NSAttributedString(string: "Delete Selected", attributes: [.foregroundColor: NSColor.accentRed, .font: NSFont.systemFont(ofSize: 11)])
            // Add glow effect
            deleteSelectedBtn.layer?.shadowColor = NSColor.accentRed.cgColor
            deleteSelectedBtn.layer?.shadowOffset = CGSize(width: 0, height: 0)
            deleteSelectedBtn.layer?.shadowRadius = 6
            deleteSelectedBtn.layer?.shadowOpacity = 0.5
        } else {
            deleteSelectedBtn.layer?.backgroundColor = NSColor.bgInput.cgColor
            deleteSelectedBtn.layer?.borderColor = NSColor.textSecondary.cgColor
            deleteSelectedBtn.attributedTitle = NSAttributedString(string: "Delete Selected", attributes: [.foregroundColor: NSColor.textSecondary, .font: NSFont.systemFont(ofSize: 11)])
            // Remove glow
            deleteSelectedBtn.layer?.shadowOpacity = 0
        }
    }
    
    func createButton(_ title: String, action: Selector) -> NSButton {
        let btn = NSButton(title: title, target: self, action: action)
        return btn
    }
    
    func log(_ message: String, type: String = "info") {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let prefix: String
        switch type {
        case "success": prefix = "[OK]"
        case "error": prefix = "[ERROR]"
        case "working": prefix = "[...]"
        default: prefix = "[i]"
        }
        
        let logMessage = "\(timestamp) \(prefix) \(message)\n"
        logText.string += logMessage
        logText.scrollToEndOfDocument(nil)
    }
    
    func updateDiskDisplay() {
        let disk = getDiskInfo()

        totalLabel.stringValue = "\(formatBytes(disk.total)) Total"
        usedLabel.stringValue = "\(formatBytes(disk.used)) Used"
        freeLabel.stringValue = "\(formatBytes(disk.free)) Free"

        // All labels grey by default
        totalLabel.textColor = NSColor.textSecondary
        usedLabel.textColor = NSColor.textSecondary
        freeLabel.textColor = NSColor.textSecondary

        comparisonLabel.stringValue = "Free: \(formatBytesDetailed(disk.free)) | Available (incl. purgeable): \(formatBytesDetailed(disk.available))"

        // Update slider bars (serves as the visual disk usage indicator)
        updateSliderBars()
    }
    
    func updateFileList() {
        currentFiles = getTestFiles()
        fileTable.reloadData()
        deleteAllBtn.isEnabled = !currentFiles.isEmpty
        updateDeleteSelectedButton()
    }

    // MARK: - NSTableViewDataSource
    func numberOfRows(in tableView: NSTableView) -> Int {
        return currentFiles.isEmpty ? 1 : currentFiles.count
    }

    // MARK: - NSTableViewDelegate
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTextField(labelWithString: "")
        cell.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        cell.textColor = NSColor.textPrimary
        cell.backgroundColor = .clear

        if currentFiles.isEmpty {
            cell.stringValue = "No test files created yet"
            cell.textColor = NSColor.textSecondary
        } else {
            let file = currentFiles[row]
            cell.stringValue = "\(file.name)  |  \(formatBytes(file.size))"
        }
        return cell
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        return !currentFiles.isEmpty
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateDeleteSelectedButton()
    }

    // MARK: - NSTextFieldDelegate
    func controlTextDidChange(_ notification: Notification) {
        if let textField = notification.object as? NSTextField, textField == customSizeField {
            customSizeChanged()
        }
    }
    
    @objc func refreshClicked() {
        // Brief visual feedback - brighten icon then fade back
        refreshBtn.contentTintColor = NSColor.textPrimary
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.refreshBtn.contentTintColor = NSColor.textSecondary
        }

        // Reset controls
        sizePopup.selectItem(at: 0)  // Back to "Select"
        customSizeField.stringValue = ""
        gbSuffixLabel.textColor = NSColor.textSecondary
        setCreateButtonEnabled(false)

        updateDiskDisplay()
        updateFileList()
        log("Refreshed disk info")
    }

    @objc func presetSizeChanged() {
        // Don't clear custom field if we're in the middle of editing it
        if !isEditingCustomField {
            customSizeField.stringValue = ""
        }
        let selected = sizePopup.titleOfSelectedItem ?? "Select"
        if selected != "Select" {
            isUpdatingFromPreset = true
            updateSliderPreview()
            isUpdatingFromPreset = false
            setCreateButtonEnabled(true)
        } else if !isEditingCustomField {
            setCreateButtonEnabled(false)
        }
    }

    func customSizeChanged() {
        isEditingCustomField = true
        let customText = customSizeField.stringValue.trimmingCharacters(in: .whitespaces)
        if !customText.isEmpty, let size = Double(customText), size > 0 {
            // Reset popup to "Select" when custom is used
            sizePopup.selectItem(at: 0)
            gbSuffixLabel.textColor = NSColor.textPrimary  // Light up GB
            updateSliderPreview()
            setCreateButtonEnabled(true)
        } else if customText.isEmpty {
            gbSuffixLabel.textColor = NSColor.textSecondary  // Dim GB
            // If custom cleared and no preset, dim button
            let selected = sizePopup.titleOfSelectedItem ?? "Select"
            if selected == "Select" {
                setCreateButtonEnabled(false)
                updateSliderBars()  // Reset slider to current usage
            }
        }
        isEditingCustomField = false
    }

    func updateSliderPreview() {
        // Don't update preview if currently creating a file
        if isCreatingFile { return }

        let disk = getDiskInfo()
        var sizeBytes: Int64 = 0

        // Check custom size first (now just a number, assumed GB)
        let customText = customSizeField.stringValue.trimmingCharacters(in: .whitespaces)
        if !customText.isEmpty, let gbValue = Double(customText), gbValue > 0 {
            sizeBytes = Int64(gbValue * 1_000_000_000)
        } else {
            // Use preset
            let sizeMap: [String: Int64] = [
                "1 GB": 1_000_000_000,
                "5 GB": 5_000_000_000,
                "10 GB": 10_000_000_000,
                "25 GB": 25_000_000_000,
                "50 GB": 50_000_000_000,
                "100 GB": 100_000_000_000
            ]
            let selectedSize = sizePopup.titleOfSelectedItem ?? "Select"
            sizeBytes = sizeMap[selectedSize] ?? 0
        }

        if sizeBytes == 0 { return }

        // Calculate target percentage
        let targetPercent = disk.total > 0 ? Double(disk.used + sizeBytes) / Double(disk.total) * 100 : 0

        // Update slider to show preview
        targetSlider.doubleValue = min(targetPercent, 100)
        sliderChanged()
    }

    @objc func sliderChanged() {
        let disk = getDiskInfo()
        let sliderPercent = targetSlider.doubleValue
        let barWidth: CGFloat = 480

        // Current used percentage
        let usedPercent = disk.total > 0 ? Double(disk.used) / Double(disk.total) * 100 : 0
        let usedWidth = CGFloat(usedPercent / 100) * barWidth
        let showTarget = sliderPercent > usedPercent

        // Set corner masks FIRST before any frame updates to prevent flash
        // Disable implicit animations for instant change
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if showTarget {
            sliderUsedBar.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        } else {
            sliderUsedBar.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
        }
        CATransaction.commit()

        // Now update frames
        sliderUsedBar.frame = NSRect(x: 0, y: 0, width: usedWidth, height: 14)

        if showTarget {
            // Slider is beyond current usage - show target bar continuing the gradient
            let targetEndX = CGFloat(sliderPercent / 100) * barWidth
            let targetBarWidth = targetEndX - usedWidth

            // Position the target bar to start where used bar ends
            sliderTargetBar.frame = NSRect(x: usedWidth, y: 0, width: targetBarWidth, height: 14)

            // Update the gradient layer position to create seamless continuation
            if let gradientLayer = sliderTargetBar.layer?.sublayers?.first as? CAGradientLayer {
                gradientLayer.frame = CGRect(x: -usedWidth, y: 0, width: barWidth, height: 14)
            }

            sliderTargetBar.isHidden = false

            // Calculate remaining space after file creation
            let targetUsedBytes = Int64(Double(disk.total) * sliderPercent / 100)
            let fileSizeNeeded = targetUsedBytes - disk.used
            let remainingAfter = disk.free - fileSizeNeeded

            // Update Free label to show projected value and light it up white
            freeLabel.stringValue = "\(formatBytes(remainingAfter)) Free"
            freeLabel.textColor = NSColor.textPrimary

            // Light up the Create button
            setCreateButtonEnabled(true)

            // Clear custom size field and reset size selector when using slider manually
            if !isEditingCustomField && !isUpdatingFromPreset {
                customSizeField.stringValue = ""
                sizePopup.selectItem(at: 0)  // Reset to "Select"
            }
        } else {
            // Slider at or below current usage
            sliderTargetBar.isHidden = true

            // Reset Free label to actual value and grey
            freeLabel.stringValue = "\(formatBytes(disk.free)) Free"
            freeLabel.textColor = NSColor.textSecondary

            // Dim the Create button
            setCreateButtonEnabled(false)
        }
    }

    func updateSliderBars() {
        let disk = getDiskInfo()
        let barWidth: CGFloat = 480

        // Set slider to current usage level
        let usedPercent = disk.total > 0 ? Double(disk.used) / Double(disk.total) * 100 : 0
        targetSlider.doubleValue = usedPercent

        // Update visual bars - all corners rounded when showing alone
        let usedWidth = CGFloat(usedPercent / 100) * barWidth
        sliderUsedBar.frame = NSRect(x: 0, y: 0, width: usedWidth, height: 14)
        sliderUsedBar.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
        sliderTargetBar.isHidden = true

        // Reset Free label to actual value and grey
        freeLabel.stringValue = "\(formatBytes(disk.free)) Free"
        freeLabel.textColor = NSColor.textSecondary
    }

    @objc func createFileClicked() {
        // If already creating, this is a cancel request
        if isCreatingFile {
            shouldCancelCreation = true
            log("Cancelling file creation...", type: "working")
            return
        }

        // Determine file size - check slider first, then custom field, then preset
        var sizeBytes: Int64
        var sizeDisplay: String

        let disk = getDiskInfo()
        let usedPercent = disk.total > 0 ? Double(disk.used) / Double(disk.total) * 100 : 0
        let sliderPercent = targetSlider.doubleValue

        if sliderPercent > usedPercent + 0.5 {
            // Slider is being used - calculate file size from target
            let targetUsedBytes = Int64(Double(disk.total) * sliderPercent / 100)
            sizeBytes = targetUsedBytes - disk.used
            let remainingAfter = disk.free - sizeBytes

            if sizeBytes <= 0 {
                log("Slider target is at or below current usage", type: "error")
                return
            }

            sizeDisplay = formatBytes(sizeBytes)
            log("Target: \(formatBytes(remainingAfter)) remaining -> Creating \(sizeDisplay) file", type: "info")
        } else {
            // Use custom size field or preset dropdown
            let customText = customSizeField.stringValue.trimmingCharacters(in: .whitespaces)
            if !customText.isEmpty, let gbValue = Double(customText), gbValue > 0 {
                sizeBytes = Int64(gbValue * 1_000_000_000)
                sizeDisplay = "\(customText) GB"
            } else {
                let sizeMap: [String: Int64] = [
                    "1 GB": 1_000_000_000,
                    "5 GB": 5_000_000_000,
                    "10 GB": 10_000_000_000,
                    "25 GB": 25_000_000_000,
                    "50 GB": 50_000_000_000,
                    "100 GB": 100_000_000_000
                ]
                let selectedSize = sizePopup.titleOfSelectedItem ?? "Select"
                if selectedSize == "Select" {
                    log("Please select a size or enter a custom value", type: "error")
                    return
                }
                sizeBytes = sizeMap[selectedSize] ?? 0
                sizeDisplay = selectedSize
            }
        }

        var fileName = fileNameField.stringValue
        if fileName.isEmpty {
            fileName = "testfile_\(String(format: "%03d", fileCounter)).dat"
        }

        let filePath = testFilesDirectory + "/" + fileName

        // Show progress UI - use the slider bar for progress
        isCreatingFile = true
        shouldCancelCreation = false

        // Calculate and store target percentage for progress display
        creationTargetPercent = disk.total > 0 ? Double(disk.used + sizeBytes) / Double(disk.total) * 100 : 0

        // Set slider to show target
        targetSlider.doubleValue = creationTargetPercent
        sliderChanged()  // Update visual

        // Disable slider during creation
        targetSlider.isEnabled = false

        // Set up the "lighting up" effect - show full target area as dimmed
        let barWidth: CGFloat = 480
        let targetWidth = CGFloat(creationTargetPercent / 100) * barWidth

        // Hide the used bar initially (it will grow from 0 as progress happens)
        sliderUsedBar.frame = NSRect(x: 0, y: 0, width: 0, height: 14)
        sliderUsedBar.alphaValue = 1.0

        // Show entire target area as dimmed
        sliderTargetBar.frame = NSRect(x: 0, y: 0, width: targetWidth, height: 14)
        if let gradientLayer = sliderTargetBar.layer?.sublayers?.first as? CAGradientLayer {
            gradientLayer.frame = CGRect(x: 0, y: 0, width: barWidth, height: 14)
        }
        sliderTargetBar.alphaValue = 0.3
        sliderTargetBar.isHidden = false

        // Change button to "Stop"
        createBtn.attributedTitle = NSAttributedString(string: "Stop", attributes: [.foregroundColor: NSColor.white, .font: NSFont.boldSystemFont(ofSize: 12)])
        createBtn.layer?.backgroundColor = NSColor.accentRed.cgColor

        log("Creating \(sizeDisplay) file: \(fileName)", type: "working")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fd = open(filePath, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
            guard fd >= 0 else {
                DispatchQueue.main.async {
                    self?.log("Error: Could not create file (errno: \(errno))", type: "error")
                    self?.finishFileCreation(success: false)
                }
                return
            }

            // Write in chunks for progress updates (50 MB chunks)
            let chunkSize: Int64 = 50_000_000
            let totalChunks = (sizeBytes + chunkSize - 1) / chunkSize
            var bytesWritten: Int64 = 0
            var success = true

            // Create a buffer of zeros
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: Int(chunkSize))
            memset(buffer, 0, Int(chunkSize))

            var wasCancelled = false
            for _ in 0..<totalChunks {
                // Check for cancellation
                if self?.shouldCancelCreation == true {
                    wasCancelled = true
                    break
                }

                let remainingBytes = sizeBytes - bytesWritten
                let writeSize = min(chunkSize, remainingBytes)

                let written = Darwin.write(fd, buffer, Int(writeSize))
                if written < 0 {
                    success = false
                    break
                }

                bytesWritten += Int64(written)

                // Update progress on main thread using slider bar with "lighting up" effect
                // Effect: bar dims, then lights up from LEFT to the target position
                let progress = Double(bytesWritten) / Double(sizeBytes)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    let barWidth: CGFloat = 480
                    let targetPercent = self.creationTargetPercent

                    // Progress lights up from 0 to target position
                    let targetWidth = CGFloat(targetPercent / 100) * barWidth
                    let litWidth = targetWidth * CGFloat(progress)

                    // Light up effect: used bar shows the "lit" portion from the left
                    self.sliderUsedBar.frame = NSRect(x: 0, y: 0, width: litWidth, height: 14)
                    self.sliderUsedBar.alphaValue = 1.0  // Full brightness for completed portion

                    // Target bar shows remaining (still dimmed) - from lit position to target
                    let remainingWidth = targetWidth - litWidth
                    if remainingWidth > 0 {
                        self.sliderTargetBar.frame = NSRect(x: litWidth, y: 0, width: remainingWidth, height: 14)
                        if let gradientLayer = self.sliderTargetBar.layer?.sublayers?.first as? CAGradientLayer {
                            gradientLayer.frame = CGRect(x: -litWidth, y: 0, width: barWidth, height: 14)
                        }
                        self.sliderTargetBar.alphaValue = 0.3  // Keep remaining dimmed
                        self.sliderTargetBar.isHidden = false
                    } else {
                        self.sliderTargetBar.isHidden = true
                    }

                    // Update Free label with remaining space (counting down)
                    let currentFree = getDiskInfo().free
                    self.freeLabel.stringValue = "\(formatBytes(currentFree)) Free"
                    self.freeLabel.textColor = NSColor.textPrimary
                }
            }

            buffer.deallocate()
            Darwin.close(fd)

            // Delete file if failed or cancelled
            if !success || wasCancelled {
                try? fm.removeItem(atPath: filePath)
            }

            DispatchQueue.main.async {
                if wasCancelled {
                    self?.log("File creation cancelled", type: "info")
                } else if success {
                    self?.log("Successfully created \(fileName) (\(sizeDisplay))", type: "success")
                    self?.fileCounter += 1
                    self?.fileNameField.stringValue = "testfile_\(String(format: "%03d", self?.fileCounter ?? 1)).dat"
                    self?.customSizeField.stringValue = "" // Clear custom field after use
                } else {
                    self?.log("Failed to create file (not enough space or write error)", type: "error")
                }
                self?.finishFileCreation(success: success && !wasCancelled)
            }
        }
    }

    func finishFileCreation(success: Bool) {
        isCreatingFile = false
        shouldCancelCreation = false
        creationTargetPercent = 0

        // Re-enable slider and reset alpha
        targetSlider.isEnabled = true
        sliderUsedBar.alphaValue = 1.0
        sliderTargetBar.alphaValue = 1.0
        sliderTargetBar.isHidden = false

        // Reset button to "Create File"
        createBtn.attributedTitle = NSAttributedString(string: "Create File", attributes: [.foregroundColor: NSColor.white, .font: NSFont.boldSystemFont(ofSize: 12)])
        createBtn.layer?.backgroundColor = NSColor(red: 34/255, green: 197/255, blue: 94/255, alpha: 1).cgColor

        // Refresh display (will reset slider bar to actual disk usage)
        updateFileList()
        updateDiskDisplay()
    }
    
    @objc func deleteSelectedClicked() {
        let selectedRow = fileTable.selectedRow
        guard selectedRow >= 0 && selectedRow < currentFiles.count else {
            log("Select a file in the list first")
            return
        }

        let fileName = currentFiles[selectedRow].name
        let filePath = testFilesDirectory + "/" + fileName

        do {
            try fm.removeItem(atPath: filePath)
            log("Deleted: \(fileName)", type: "success")
        } catch {
            log("Failed to delete: \(error.localizedDescription)", type: "error")
        }

        updateFileList()
        updateDiskDisplay()
    }
    
    @objc func deleteAllClicked() {
        let alert = NSAlert()
        alert.messageText = "Delete all test files?"
        alert.informativeText = "This will delete all files in \(testFilesDirectory)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Delete All")
        alert.addButton(withTitle: "Cancel")
        
        if alert.runModal() == .alertFirstButtonReturn {
            let files = getTestFiles()
            for file in files {
                let path = testFilesDirectory + "/" + file.name
                try? fm.removeItem(atPath: path)
            }
            log("Deleted all test files", type: "success")
            updateFileList()
            updateDiskDisplay()
        }
    }
    
    @objc func openFolderClicked() {
        NSWorkspace.shared.open(URL(fileURLWithPath: testFilesDirectory))
    }

    @objc func saveLogsClicked() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.plainText]
        savePanel.nameFieldStringValue = "DiskSpaceTester_log.txt"
        savePanel.title = "Save Logs"

        if savePanel.runModal() == .OK, let url = savePanel.url {
            do {
                try logText.string.write(to: url, atomically: true, encoding: .utf8)
                log("Logs saved to: \(url.lastPathComponent)", type: "success")
            } catch {
                log("Failed to save logs: \(error.localizedDescription)", type: "error")
            }
        }
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    var windowController: DiskTesterWindow!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Create test directory if needed
        if !fm.fileExists(atPath: testFilesDirectory) {
            try? fm.createDirectory(atPath: testFilesDirectory, withIntermediateDirectories: true)
        }
        
        windowController = DiskTesterWindow()
        windowController.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

// MARK: - Main Entry Point
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
