<#
    Disk Space Test Utility v2.0
    Run as Administrator: Right-click > Run with PowerShell
    Or: powershell -ExecutionPolicy Bypass -File DiskSpaceTester.ps1
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Check for admin privileges
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# ============== CONFIGURATION ==============
$script:testFilesDir = "C:\DiskSpaceTest"
$script:createdFiles = @()
$script:isCreatingFile = $false
$script:shouldCancelCreation = $false
$script:fileCounter = 1
$script:isEditingCustomField = $false
$script:isUpdatingFromPreset = $false

# Create test directory if it doesn't exist
if (!(Test-Path $script:testFilesDir)) {
    New-Item -ItemType Directory -Path $script:testFilesDir -Force | Out-Null
}

# ============== COLORS ==============
$bgDark = [System.Drawing.Color]::FromArgb(18, 18, 24)
$bgCard = [System.Drawing.Color]::FromArgb(28, 28, 36)
$bgInput = [System.Drawing.Color]::FromArgb(38, 38, 48)
$textPrimary = [System.Drawing.Color]::FromArgb(228, 228, 231)
$textSecondary = [System.Drawing.Color]::FromArgb(113, 113, 122)
$accentGreen = [System.Drawing.Color]::FromArgb(34, 197, 94)
$accentGreenDim = [System.Drawing.Color]::FromArgb(80, 34, 197, 94)
$accentRed = [System.Drawing.Color]::FromArgb(248, 113, 113)
$accentRedDim = [System.Drawing.Color]::FromArgb(60, 30, 30)

# Gradient colors for slider
$gradientGreen = [System.Drawing.Color]::FromArgb(80, 160, 100)
$gradientYellow = [System.Drawing.Color]::FromArgb(180, 160, 80)
$gradientRed = [System.Drawing.Color]::FromArgb(180, 100, 100)

# ============== MAIN FORM ==============
$form = New-Object System.Windows.Forms.Form
$form.Text = "Disk Space Tester"
$form.Size = New-Object System.Drawing.Size(600, 545)
$form.StartPosition = "CenterScreen"
$form.BackColor = $bgDark
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

# ============== SCRIPT-SCOPE UI REFERENCES ==============
$script:lblTotalValue = $null
$script:lblUsedValue = $null
$script:lblFreeValue = $null
$script:gradientPanel = $null
$script:sliderValue = 0
$script:isDraggingSlider = $false
$script:cmbSize = $null
$script:txtCustomSize = $null
$script:txtFileName = $null
$script:lblGB = $null
$script:btnCreate = $null
$script:listFiles = $null
$script:btnDeleteSelected = $null
$script:btnDeleteAll = $null
$script:txtLog = $null

# ============== HELPER FUNCTIONS ==============
function Format-FileSize {
    param([long]$bytes)
    # Use decimal units to match Finder/Explorer
    if ($bytes -ge 1000000000000) { return "{0:N1} TB" -f ($bytes / 1000000000000) }
    if ($bytes -ge 1000000000) { return "{0:N0} GB" -f ($bytes / 1000000000) }
    if ($bytes -ge 1000000) { return "{0:N0} MB" -f ($bytes / 1000000) }
    return "{0:N0} KB" -f ($bytes / 1000)
}

function Get-DiskInfo {
    $drive = Get-PSDrive -Name C
    return @{
        Free = $drive.Free
        Used = $drive.Used
        Total = $drive.Free + $drive.Used
    }
}

function Get-GradientColor {
    param([double]$percent)
    # Interpolate through green -> yellow -> red
    if ($percent -le 60) {
        # Green to Yellow (0-60%)
        $t = $percent / 60
        $r = [int]($gradientGreen.R + ($gradientYellow.R - $gradientGreen.R) * $t)
        $g = [int]($gradientGreen.G + ($gradientYellow.G - $gradientGreen.G) * $t)
        $b = [int]($gradientGreen.B + ($gradientYellow.B - $gradientGreen.B) * $t)
    } else {
        # Yellow to Red (60-100%)
        $t = ($percent - 60) / 40
        $r = [int]($gradientYellow.R + ($gradientRed.R - $gradientYellow.R) * $t)
        $g = [int]($gradientYellow.G + ($gradientRed.G - $gradientYellow.G) * $t)
        $b = [int]($gradientYellow.B + ($gradientRed.B - $gradientYellow.B) * $t)
    }
    return [System.Drawing.Color]::FromArgb($r, $g, $b)
}

function Update-DiskDisplay {
    $disk = Get-DiskInfo
    $usedPercent = [math]::Round(($disk.Used / $disk.Total) * 100, 1)

    $script:lblTotalValue.Text = "$(Format-FileSize $disk.Total) Total"
    $script:lblUsedValue.Text = "$(Format-FileSize $disk.Used) Used"
    $script:lblFreeValue.Text = "$(Format-FileSize $disk.Free) Free"

    # All grey by default
    $script:lblTotalValue.ForeColor = $textSecondary
    $script:lblUsedValue.ForeColor = $textSecondary
    $script:lblFreeValue.ForeColor = $textSecondary

    # Update slider bars
    Update-SliderBars
}

function Update-SliderBars {
    $disk = Get-DiskInfo
    $usedPercent = if ($disk.Total -gt 0) { ($disk.Used / $disk.Total) * 100 } else { 0 }

    $script:sliderValue = [math]::Min([math]::Max([int]$usedPercent, 0), 100)

    # Redraw the gradient bar
    $script:gradientPanel.Invalidate()
}

function Update-SliderPreview {
    if ($script:isCreatingFile) { return }

    $disk = Get-DiskInfo
    $sizeBytes = 0

    # Check custom size first
    $customText = $script:txtCustomSize.Text.Trim()
    if ($customText -ne "" -and $customText -match '^\d+\.?\d*$') {
        $gbValue = [double]$customText
        if ($gbValue -gt 0) {
            $sizeBytes = [long]($gbValue * 1000000000)
        }
    } else {
        # Use preset
        $selectedSize = $script:cmbSize.SelectedItem
        $sizeMap = @{
            "1 GB" = 1000000000
            "5 GB" = 5000000000
            "10 GB" = 10000000000
            "25 GB" = 25000000000
            "50 GB" = 50000000000
            "100 GB" = 100000000000
        }
        if ($sizeMap.ContainsKey($selectedSize)) {
            $sizeBytes = $sizeMap[$selectedSize]
        }
    }

    if ($sizeBytes -eq 0) { return }

    # Calculate target percentage
    $targetPercent = if ($disk.Total -gt 0) { (($disk.Used + $sizeBytes) / $disk.Total) * 100 } else { 0 }
    $script:sliderValue = [math]::Min([int]$targetPercent, 100)

    Update-SliderChanged
}

function Update-SliderChanged {
    $disk = Get-DiskInfo
    $sliderPercent = $script:sliderValue
    $usedPercent = if ($disk.Total -gt 0) { ($disk.Used / $disk.Total) * 100 } else { 0 }

    $showTarget = $sliderPercent -gt $usedPercent

    if ($showTarget) {
        # Calculate remaining space after file creation
        $targetUsedBytes = [long](($disk.Total * $sliderPercent) / 100)
        $fileSizeNeeded = $targetUsedBytes - $disk.Used
        $remainingAfter = $disk.Free - $fileSizeNeeded

        # Update Free label to show projected value
        $script:lblFreeValue.Text = "$(Format-FileSize $remainingAfter) Free"
        $script:lblFreeValue.ForeColor = $textPrimary

        # Enable Create button
        Set-CreateButtonEnabled $true

        # Clear custom/preset if manually using slider
        if (-not $script:isEditingCustomField -and -not $script:isUpdatingFromPreset) {
            $script:txtCustomSize.Text = ""
            $script:cmbSize.SelectedIndex = 0
        }
    } else {
        # Reset Free label
        $script:lblFreeValue.Text = "$(Format-FileSize $disk.Free) Free"
        $script:lblFreeValue.ForeColor = $textSecondary

        # Disable Create button
        Set-CreateButtonEnabled $false
    }

    # Redraw gradient bar
    $script:gradientPanel.Invalidate()
}

function Set-CreateButtonEnabled {
    param([bool]$enabled)
    if ($enabled) {
        $script:btnCreate.BackColor = $accentGreen
        $script:btnCreate.ForeColor = [System.Drawing.Color]::White
    } else {
        $script:btnCreate.BackColor = $accentGreenDim
        $script:btnCreate.ForeColor = [System.Drawing.Color]::FromArgb(128, 255, 255, 255)
    }
}

function Update-DeleteSelectedButton {
    $hasSelection = $script:listFiles.SelectedIndex -ge 0
    if ($hasSelection) {
        $script:btnDeleteSelected.BackColor = $accentRedDim
        $script:btnDeleteSelected.FlatAppearance.BorderColor = $accentRed
        $script:btnDeleteSelected.ForeColor = $accentRed
    } else {
        $script:btnDeleteSelected.BackColor = $bgInput
        $script:btnDeleteSelected.FlatAppearance.BorderColor = $textSecondary
        $script:btnDeleteSelected.ForeColor = $textSecondary
    }
}

function Update-FileList {
    $script:listFiles.Items.Clear()

    if (Test-Path $script:testFilesDir) {
        $files = Get-ChildItem -Path $script:testFilesDir -File -ErrorAction SilentlyContinue
        foreach ($file in $files) {
            $sizeStr = Format-FileSize $file.Length
            $script:listFiles.Items.Add("$($file.Name)  |  $sizeStr")
        }
    }

    $script:btnDeleteAll.Enabled = ($script:listFiles.Items.Count -gt 0)
    Update-DeleteSelectedButton
}

function Write-Log {
    param([string]$message, [string]$type = "info")
    $timestamp = Get-Date -Format "HH:mm:ss"
    $prefix = switch ($type) {
        "success" { "[OK]" }
        "error" { "[ERROR]" }
        "working" { "[...]" }
        default { "[i]" }
    }
    $script:txtLog.AppendText("$timestamp $prefix $message`r`n")
    $script:txtLog.ScrollToCaret()
}

# ============== ADMIN WARNING ==============
$yOffset = 20
if (-not $isAdmin) {
    $lblAdminWarning = New-Object System.Windows.Forms.Label
    $lblAdminWarning.Text = "Not running as Administrator - some operations may fail"
    $lblAdminWarning.Location = New-Object System.Drawing.Point(20, 10)
    $lblAdminWarning.Size = New-Object System.Drawing.Size(540, 18)
    $lblAdminWarning.ForeColor = [System.Drawing.Color]::FromArgb(251, 191, 36)
    $lblAdminWarning.BackColor = [System.Drawing.Color]::FromArgb(40, 35, 20)
    $lblAdminWarning.TextAlign = "MiddleCenter"
    $lblAdminWarning.Font = New-Object System.Drawing.Font("Segoe UI", 8)
    $form.Controls.Add($lblAdminWarning)
    $yOffset = 35
}

# ============== CARD 1: DISK SPACE + CREATE FILE ==============
$panelMain = New-Object System.Windows.Forms.Panel
$panelMain.Location = New-Object System.Drawing.Point(20, $yOffset)
$panelMain.Size = New-Object System.Drawing.Size(540, 165)
$panelMain.BackColor = $bgCard
$form.Controls.Add($panelMain)

# Refresh icon button (top right)
$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Text = [char]0x21BB  # Unicode refresh symbol
$btnRefresh.Location = New-Object System.Drawing.Point(505, 8)
$btnRefresh.Size = New-Object System.Drawing.Size(24, 24)
$btnRefresh.FlatStyle = "Flat"
$btnRefresh.FlatAppearance.BorderSize = 0
$btnRefresh.BackColor = $bgCard
$btnRefresh.ForeColor = $textSecondary
$btnRefresh.Font = New-Object System.Drawing.Font("Segoe UI", 11)
$btnRefresh.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnRefresh.Add_Click({
    $btnRefresh.ForeColor = $textPrimary

    # Reset controls
    $script:cmbSize.SelectedIndex = 0
    $script:txtCustomSize.Text = ""
    $script:lblGB.ForeColor = $textSecondary
    Set-CreateButtonEnabled $false

    Update-DiskDisplay
    Update-FileList
    Write-Log "Refreshed disk info"
    Start-Sleep -Milliseconds 100
    $btnRefresh.ForeColor = $textSecondary
})
$panelMain.Controls.Add($btnRefresh)

# Gradient progress bar (with mouse interaction for slider)
$script:gradientPanel = New-Object System.Windows.Forms.Panel
$script:gradientPanel.Location = New-Object System.Drawing.Point(15, 12)
$script:gradientPanel.Size = New-Object System.Drawing.Size(480, 18)
$script:gradientPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 40, 48)
$script:gradientPanel.Cursor = [System.Windows.Forms.Cursors]::Hand

# Enable double buffering to reduce flicker during drag
$script:gradientPanel.GetType().GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]::Instance -bor [System.Reflection.BindingFlags]::NonPublic).SetValue($script:gradientPanel, $true, $null)

$panelMain.Controls.Add($script:gradientPanel)

# Mouse handlers for slider interaction
$script:gradientPanel.Add_MouseDown({
    param($sender, $e)
    $script:isDraggingSlider = $true
    $percent = [math]::Min(100, [math]::Max(0, ($e.X / $script:gradientPanel.Width) * 100))
    $script:sliderValue = [int]$percent
    Update-SliderChanged
})
$script:gradientPanel.Add_MouseMove({
    param($sender, $e)
    if ($script:isDraggingSlider) {
        $percent = [math]::Min(100, [math]::Max(0, ($e.X / $script:gradientPanel.Width) * 100))
        $script:sliderValue = [int]$percent
        Update-SliderChanged
    }
})
$script:gradientPanel.Add_MouseUp({
    $script:isDraggingSlider = $false
})

# Custom paint for gradient
$script:gradientPanel.Add_Paint({
    param($sender, $e)
    $g = $e.Graphics
    $width = $script:gradientPanel.Width
    $height = $script:gradientPanel.Height

    $disk = Get-DiskInfo
    $usedPercent = if ($disk.Total -gt 0) { ($disk.Used / $disk.Total) * 100 } else { 0 }
    $sliderPercent = $script:sliderValue

    # Draw used bar with gradient
    $usedWidth = [int](($usedPercent / 100) * $width)
    if ($usedWidth -gt 0) {
        for ($x = 0; $x -lt $usedWidth; $x++) {
            $pct = ($x / $width) * 100
            $color = Get-GradientColor $pct
            $pen = New-Object System.Drawing.Pen($color)
            $g.DrawLine($pen, $x, 0, $x, $height)
            $pen.Dispose()
        }
    }

    # Draw target bar (semi-transparent) if slider is ahead
    if ($sliderPercent -gt $usedPercent) {
        $targetWidth = [int](($sliderPercent / 100) * $width)
        for ($x = $usedWidth; $x -lt $targetWidth; $x++) {
            $pct = ($x / $width) * 100
            $baseColor = Get-GradientColor $pct
            $color = [System.Drawing.Color]::FromArgb(100, $baseColor.R, $baseColor.G, $baseColor.B)
            $pen = New-Object System.Drawing.Pen($color)
            $g.DrawLine($pen, $x, 0, $x, $height)
            $pen.Dispose()
        }
    }
})

# Stats row: Total | Used | Free
$script:lblTotalValue = New-Object System.Windows.Forms.Label
$script:lblTotalValue.Text = "-- Total"
$script:lblTotalValue.Location = New-Object System.Drawing.Point(15, 52)
$script:lblTotalValue.Size = New-Object System.Drawing.Size(120, 18)
$script:lblTotalValue.ForeColor = $textSecondary
$script:lblTotalValue.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$panelMain.Controls.Add($script:lblTotalValue)

$script:lblUsedValue = New-Object System.Windows.Forms.Label
$script:lblUsedValue.Text = "-- Used"
$script:lblUsedValue.Location = New-Object System.Drawing.Point(140, 52)
$script:lblUsedValue.Size = New-Object System.Drawing.Size(120, 18)
$script:lblUsedValue.ForeColor = $textSecondary
$script:lblUsedValue.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$panelMain.Controls.Add($script:lblUsedValue)

$script:lblFreeValue = New-Object System.Windows.Forms.Label
$script:lblFreeValue.Text = "-- Free"
$script:lblFreeValue.Location = New-Object System.Drawing.Point(265, 52)
$script:lblFreeValue.Size = New-Object System.Drawing.Size(220, 18)
$script:lblFreeValue.ForeColor = $textSecondary
$script:lblFreeValue.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$panelMain.Controls.Add($script:lblFreeValue)

# Divider
$divider = New-Object System.Windows.Forms.Panel
$divider.Location = New-Object System.Drawing.Point(15, 75)
$divider.Size = New-Object System.Drawing.Size(510, 1)
$divider.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 60)
$panelMain.Controls.Add($divider)

# Create controls row
$lblSize = New-Object System.Windows.Forms.Label
$lblSize.Text = "Size"
$lblSize.Location = New-Object System.Drawing.Point(15, 85)
$lblSize.Size = New-Object System.Drawing.Size(40, 16)
$lblSize.ForeColor = $textSecondary
$lblSize.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelMain.Controls.Add($lblSize)

$script:cmbSize = New-Object System.Windows.Forms.ComboBox
$script:cmbSize.Location = New-Object System.Drawing.Point(15, 103)
$script:cmbSize.Size = New-Object System.Drawing.Size(90, 28)
$script:cmbSize.DropDownStyle = "DropDownList"
$script:cmbSize.BackColor = $bgInput
$script:cmbSize.ForeColor = $textPrimary
$script:cmbSize.FlatStyle = "Flat"
$script:cmbSize.Items.AddRange(@("Select", "1 GB", "5 GB", "10 GB", "25 GB", "50 GB", "100 GB"))
$script:cmbSize.SelectedIndex = 0
$script:cmbSize.Add_SelectedIndexChanged({
    if (-not $script:isEditingCustomField) {
        $script:txtCustomSize.Text = ""
    }
    $selected = $script:cmbSize.SelectedItem
    if ($selected -ne "Select") {
        $script:isUpdatingFromPreset = $true
        Update-SliderPreview
        $script:isUpdatingFromPreset = $false
        Set-CreateButtonEnabled $true
    } elseif (-not $script:isEditingCustomField) {
        Set-CreateButtonEnabled $false
    }
})
$panelMain.Controls.Add($script:cmbSize)

# Custom size field
$lblCustom = New-Object System.Windows.Forms.Label
$lblCustom.Text = "Custom"
$lblCustom.Location = New-Object System.Drawing.Point(120, 85)
$lblCustom.Size = New-Object System.Drawing.Size(50, 16)
$lblCustom.ForeColor = $textSecondary
$lblCustom.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelMain.Controls.Add($lblCustom)

$script:txtCustomSize = New-Object System.Windows.Forms.TextBox
$script:txtCustomSize.Location = New-Object System.Drawing.Point(120, 103)
$script:txtCustomSize.Size = New-Object System.Drawing.Size(50, 28)
$script:txtCustomSize.BackColor = $bgInput
$script:txtCustomSize.ForeColor = $textPrimary
$script:txtCustomSize.BorderStyle = "FixedSingle"
$script:txtCustomSize.TextAlign = "Right"
$script:txtCustomSize.Add_TextChanged({
    $script:isEditingCustomField = $true
    $customText = $script:txtCustomSize.Text.Trim()
    if ($customText -ne "" -and $customText -match '^\d+\.?\d*$') {
        $script:cmbSize.SelectedIndex = 0
        $script:lblGB.ForeColor = $textPrimary
        Update-SliderPreview
        Set-CreateButtonEnabled $true
    } elseif ($customText -eq "") {
        $script:lblGB.ForeColor = $textSecondary
        $selected = $script:cmbSize.SelectedItem
        if ($selected -eq "Select") {
            Set-CreateButtonEnabled $false
            Update-SliderBars
        }
    }
    $script:isEditingCustomField = $false
})
$script:txtCustomSize.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        $script:btnCreate.PerformClick()
        $e.SuppressKeyPress = $true
    }
})
$panelMain.Controls.Add($script:txtCustomSize)

$script:lblGB = New-Object System.Windows.Forms.Label
$script:lblGB.Text = "GB"
$script:lblGB.Location = New-Object System.Drawing.Point(173, 107)
$script:lblGB.Size = New-Object System.Drawing.Size(25, 18)
$script:lblGB.ForeColor = $textSecondary
$script:lblGB.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$panelMain.Controls.Add($script:lblGB)

# File Name
$lblName = New-Object System.Windows.Forms.Label
$lblName.Text = "File Name"
$lblName.Location = New-Object System.Drawing.Point(210, 85)
$lblName.Size = New-Object System.Drawing.Size(80, 16)
$lblName.ForeColor = $textSecondary
$lblName.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelMain.Controls.Add($lblName)

$script:txtFileName = New-Object System.Windows.Forms.TextBox
$script:txtFileName.Location = New-Object System.Drawing.Point(210, 103)
$script:txtFileName.Size = New-Object System.Drawing.Size(170, 28)
$script:txtFileName.BackColor = $bgInput
$script:txtFileName.ForeColor = $textPrimary
$script:txtFileName.BorderStyle = "FixedSingle"
$script:txtFileName.Text = "testfile_001.dat"
$panelMain.Controls.Add($script:txtFileName)

# Create Button
$script:btnCreate = New-Object System.Windows.Forms.Button
$script:btnCreate.Text = "Create File"
$script:btnCreate.Location = New-Object System.Drawing.Point(395, 101)
$script:btnCreate.Size = New-Object System.Drawing.Size(130, 32)
$script:btnCreate.FlatStyle = "Flat"
$script:btnCreate.FlatAppearance.BorderSize = 0
$script:btnCreate.BackColor = $accentGreenDim
$script:btnCreate.ForeColor = [System.Drawing.Color]::FromArgb(128, 255, 255, 255)
$script:btnCreate.Font = New-Object System.Drawing.Font("Segoe UI Semibold", 9)
$script:btnCreate.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:btnCreate.Add_Click({
    # If already creating, this is a cancel request
    if ($script:isCreatingFile) {
        $script:shouldCancelCreation = $true
        Write-Log "Cancelling file creation..." "working"
        return
    }

    # Determine file size - check custom and preset FIRST before slider
    $disk = Get-DiskInfo
    $sizeBytes = 0
    $sizeDisplay = ""

    # First priority: custom size field
    $customText = $script:txtCustomSize.Text.Trim()
    if ($customText -ne "" -and $customText -match '^\d+\.?\d*$') {
        $gbValue = [double]$customText
        $sizeBytes = [long]($gbValue * 1000000000)
        $sizeDisplay = "$customText GB"
    }
    # Second priority: preset dropdown
    elseif ($script:cmbSize.SelectedItem -ne "Select") {
        $sizeMap = @{
            "1 GB" = 1000000000
            "5 GB" = 5000000000
            "10 GB" = 10000000000
            "25 GB" = 25000000000
            "50 GB" = 50000000000
            "100 GB" = 100000000000
        }
        $selectedSize = $script:cmbSize.SelectedItem
        $sizeBytes = $sizeMap[$selectedSize]
        $sizeDisplay = $selectedSize
    }
    # Third priority: slider position (only if neither custom nor preset is set)
    else {
        $usedPercent = if ($disk.Total -gt 0) { ($disk.Used / $disk.Total) * 100 } else { 0 }
        $sliderPercent = $script:sliderValue
        if ($sliderPercent -gt $usedPercent + 0.5) {
            $targetUsedBytes = [long](($disk.Total * $sliderPercent) / 100)
            $sizeBytes = $targetUsedBytes - $disk.Used
            $sizeDisplay = Format-FileSize $sizeBytes
        }
    }

    if ($sizeBytes -le 0) {
        Write-Log "Please select a size or enter a custom value" "error"
        return
    }

    $fileName = $script:txtFileName.Text
    if ([string]::IsNullOrWhiteSpace($fileName)) {
        $fileName = "testfile_$(Get-Date -Format 'HHmmss').dat"
    }

    $filePath = Join-Path $script:testFilesDir $fileName

    # Update UI for creation
    $script:isCreatingFile = $true
    $script:shouldCancelCreation = $false
    $script:btnCreate.Text = "Stop"
    $script:btnCreate.BackColor = $accentRed

    Write-Log "Creating $sizeDisplay file: $fileName" "working"
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor

    # Create file using fsutil (instant allocation)
    try {
        $result = & fsutil file createnew $filePath $sizeBytes 2>&1

        if ($LASTEXITCODE -eq 0) {
            Write-Log "Allocating disk space..." "working"
            $result2 = & fsutil file setvaliddata $filePath $sizeBytes 2>&1

            if ($LASTEXITCODE -eq 0) {
                Write-Log "Successfully created $fileName ($sizeDisplay)" "success"

                # Auto-increment filename
                if ($script:txtFileName.Text -match '_(\d+)\.') {
                    $num = [int]$matches[1] + 1
                    $script:txtFileName.Text = $script:txtFileName.Text -replace '_\d+\.', ('_{0:D3}.' -f $num)
                }
                $script:txtCustomSize.Text = ""
            } else {
                Write-Log "File created but space allocation failed (need admin?)" "error"
            }
        } else {
            Write-Log "Failed to create file: $result" "error"
        }
    }
    catch {
        Write-Log "Error: $_" "error"
    }

    # Reset UI
    $script:isCreatingFile = $false
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    $script:btnCreate.Text = "Create File"
    Set-CreateButtonEnabled $true

    Update-FileList
    Update-DiskDisplay
})
$panelMain.Controls.Add($script:btnCreate)

# Comparison label at bottom
$lblComparison = New-Object System.Windows.Forms.Label
$lblComparison.Text = "Test files location: C:\DiskSpaceTest"
$lblComparison.Location = New-Object System.Drawing.Point(15, 142)
$lblComparison.Size = New-Object System.Drawing.Size(510, 18)
$lblComparison.ForeColor = $textSecondary
$lblComparison.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelMain.Controls.Add($lblComparison)

# ============== CARD 2: FILE LIST ==============
$panelFiles = New-Object System.Windows.Forms.Panel
$panelFiles.Location = New-Object System.Drawing.Point(20, ($yOffset + 175))
$panelFiles.Size = New-Object System.Drawing.Size(540, 165)
$panelFiles.BackColor = $bgCard
$form.Controls.Add($panelFiles)

$lblFilesTitle = New-Object System.Windows.Forms.Label
$lblFilesTitle.Text = "CREATED TEST FILES"
$lblFilesTitle.Location = New-Object System.Drawing.Point(15, 12)
$lblFilesTitle.Size = New-Object System.Drawing.Size(200, 16)
$lblFilesTitle.ForeColor = $textSecondary
$lblFilesTitle.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelFiles.Controls.Add($lblFilesTitle)

$script:listFiles = New-Object System.Windows.Forms.ListBox
$script:listFiles.Location = New-Object System.Drawing.Point(15, 32)
$script:listFiles.Size = New-Object System.Drawing.Size(510, 88)
$script:listFiles.BackColor = $bgInput
$script:listFiles.ForeColor = $textPrimary
$script:listFiles.BorderStyle = "FixedSingle"
$script:listFiles.Font = New-Object System.Drawing.Font("Consolas", 9)
$script:listFiles.Add_SelectedIndexChanged({ Update-DeleteSelectedButton })
$panelFiles.Controls.Add($script:listFiles)

# Delete Selected Button with glow
$script:btnDeleteSelected = New-Object System.Windows.Forms.Button
$script:btnDeleteSelected.Text = "Delete Selected"
$script:btnDeleteSelected.Location = New-Object System.Drawing.Point(15, 128)
$script:btnDeleteSelected.Size = New-Object System.Drawing.Size(120, 28)
$script:btnDeleteSelected.FlatStyle = "Flat"
$script:btnDeleteSelected.FlatAppearance.BorderColor = $textSecondary
$script:btnDeleteSelected.FlatAppearance.BorderSize = 1
$script:btnDeleteSelected.BackColor = $bgInput
$script:btnDeleteSelected.ForeColor = $textSecondary
$script:btnDeleteSelected.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$script:btnDeleteSelected.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:btnDeleteSelected.Add_Click({
    if ($script:listFiles.SelectedIndex -ge 0) {
        $selectedItem = $script:listFiles.SelectedItem
        $fileName = ($selectedItem -split '\|')[0].Trim()
        $filePath = Join-Path $script:testFilesDir $fileName

        try {
            Remove-Item $filePath -Force
            Write-Log "Deleted: $fileName" "success"
        }
        catch {
            Write-Log "Failed to delete: $_" "error"
        }

        Update-FileList
        Update-DiskDisplay
    }
})
$panelFiles.Controls.Add($script:btnDeleteSelected)

# Delete All Button with hover
$script:btnDeleteAll = New-Object System.Windows.Forms.Button
$script:btnDeleteAll.Text = "Delete All"
$script:btnDeleteAll.Location = New-Object System.Drawing.Point(145, 128)
$script:btnDeleteAll.Size = New-Object System.Drawing.Size(100, 28)
$script:btnDeleteAll.FlatStyle = "Flat"
$script:btnDeleteAll.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(128, $accentRed.R, $accentRed.G, $accentRed.B)
$script:btnDeleteAll.FlatAppearance.BorderSize = 1
$script:btnDeleteAll.BackColor = $bgInput
$script:btnDeleteAll.ForeColor = [System.Drawing.Color]::FromArgb(178, $accentRed.R, $accentRed.G, $accentRed.B)
$script:btnDeleteAll.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$script:btnDeleteAll.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:btnDeleteAll.Add_MouseEnter({
    $script:btnDeleteAll.BackColor = $accentRedDim
    $script:btnDeleteAll.FlatAppearance.BorderColor = $accentRed
    $script:btnDeleteAll.ForeColor = $accentRed
})
$script:btnDeleteAll.Add_MouseLeave({
    $script:btnDeleteAll.BackColor = $bgInput
    $script:btnDeleteAll.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(128, $accentRed.R, $accentRed.G, $accentRed.B)
    $script:btnDeleteAll.ForeColor = [System.Drawing.Color]::FromArgb(178, $accentRed.R, $accentRed.G, $accentRed.B)
})
$script:btnDeleteAll.Enabled = $false
$script:btnDeleteAll.Add_Click({
    $result = [System.Windows.Forms.MessageBox]::Show(
        "Delete all test files in $script:testFilesDir?",
        "Confirm Delete",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )

    if ($result -eq [System.Windows.Forms.DialogResult]::Yes) {
        try {
            Get-ChildItem $script:testFilesDir -File | Remove-Item -Force
            Write-Log "Deleted all test files" "success"
        }
        catch {
            Write-Log "Error deleting files: $_" "error"
        }

        Update-FileList
        Update-DiskDisplay
    }
})
$panelFiles.Controls.Add($script:btnDeleteAll)

# Open Folder Button with hover
$btnOpenFolder = New-Object System.Windows.Forms.Button
$btnOpenFolder.Text = "Open Folder"
$btnOpenFolder.Location = New-Object System.Drawing.Point(425, 128)
$btnOpenFolder.Size = New-Object System.Drawing.Size(100, 28)
$btnOpenFolder.FlatStyle = "Flat"
$btnOpenFolder.FlatAppearance.BorderColor = $textSecondary
$btnOpenFolder.FlatAppearance.BorderSize = 1
$btnOpenFolder.BackColor = $bgInput
$btnOpenFolder.ForeColor = $textSecondary
$btnOpenFolder.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$btnOpenFolder.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnOpenFolder.Add_MouseEnter({
    $btnOpenFolder.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 60)
    $btnOpenFolder.FlatAppearance.BorderColor = $textPrimary
    $btnOpenFolder.ForeColor = $textPrimary
})
$btnOpenFolder.Add_MouseLeave({
    $btnOpenFolder.BackColor = $bgInput
    $btnOpenFolder.FlatAppearance.BorderColor = $textSecondary
    $btnOpenFolder.ForeColor = $textSecondary
})
$btnOpenFolder.Add_Click({ Start-Process explorer.exe $script:testFilesDir })
$panelFiles.Controls.Add($btnOpenFolder)

# ============== CARD 3: LOG ==============
$panelLog = New-Object System.Windows.Forms.Panel
$panelLog.Location = New-Object System.Drawing.Point(20, ($yOffset + 350))
$panelLog.Size = New-Object System.Drawing.Size(540, 125)
$panelLog.BackColor = $bgCard
$form.Controls.Add($panelLog)

$lblLogTitle = New-Object System.Windows.Forms.Label
$lblLogTitle.Text = "LOG"
$lblLogTitle.Location = New-Object System.Drawing.Point(15, 15)
$lblLogTitle.Size = New-Object System.Drawing.Size(200, 16)
$lblLogTitle.ForeColor = $textSecondary
$lblLogTitle.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$panelLog.Controls.Add($lblLogTitle)

# Save Logs Button with hover
$btnSaveLogs = New-Object System.Windows.Forms.Button
$btnSaveLogs.Text = "Save"
$btnSaveLogs.Location = New-Object System.Drawing.Point(470, 12)
$btnSaveLogs.Size = New-Object System.Drawing.Size(55, 22)
$btnSaveLogs.FlatStyle = "Flat"
$btnSaveLogs.FlatAppearance.BorderColor = $textSecondary
$btnSaveLogs.FlatAppearance.BorderSize = 1
$btnSaveLogs.BackColor = $bgInput
$btnSaveLogs.ForeColor = $textSecondary
$btnSaveLogs.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$btnSaveLogs.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnSaveLogs.Add_MouseEnter({
    $btnSaveLogs.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 60)
    $btnSaveLogs.FlatAppearance.BorderColor = $textPrimary
    $btnSaveLogs.ForeColor = $textPrimary
})
$btnSaveLogs.Add_MouseLeave({
    $btnSaveLogs.BackColor = $bgInput
    $btnSaveLogs.FlatAppearance.BorderColor = $textSecondary
    $btnSaveLogs.ForeColor = $textSecondary
})
$btnSaveLogs.Add_Click({
    $saveDialog = New-Object System.Windows.Forms.SaveFileDialog
    $saveDialog.Filter = "Text files (*.txt)|*.txt|All files (*.*)|*.*"
    $saveDialog.FileName = "DiskSpaceTester_log.txt"
    $saveDialog.Title = "Save Logs"

    if ($saveDialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        try {
            $script:txtLog.Text | Out-File -FilePath $saveDialog.FileName -Encoding UTF8
            Write-Log "Logs saved to: $($saveDialog.FileName | Split-Path -Leaf)" "success"
        }
        catch {
            Write-Log "Failed to save logs: $_" "error"
        }
    }
})
$panelLog.Controls.Add($btnSaveLogs)

$script:txtLog = New-Object System.Windows.Forms.TextBox
$script:txtLog.Location = New-Object System.Drawing.Point(15, 42)
$script:txtLog.Size = New-Object System.Drawing.Size(510, 68)
$script:txtLog.Multiline = $true
$script:txtLog.ScrollBars = "Vertical"
$script:txtLog.ReadOnly = $true
$script:txtLog.BackColor = [System.Drawing.Color]::FromArgb(15, 15, 20)
$script:txtLog.ForeColor = $textSecondary
$script:txtLog.BorderStyle = "FixedSingle"
$script:txtLog.Font = New-Object System.Drawing.Font("Consolas", 8)
$panelLog.Controls.Add($script:txtLog)

# ============== INITIALIZE ==============
Update-DiskDisplay
Update-FileList
Write-Log "Disk Space Test Utility v2.0 started" "info"
Write-Log "Test files directory: $script:testFilesDir" "info"

if (-not $isAdmin) {
    Write-Log "Warning: Run as Administrator for full functionality" "error"
}

# Show the form
[void]$form.ShowDialog()
