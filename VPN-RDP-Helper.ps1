Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class VpnHelperWin32 {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT {
        public int X;
        public int Y;
    }

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);

    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT point);

    [DllImport("user32.dll")]
    public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
}
"@

$ErrorActionPreference = "Stop"

$appName = "VPN and RDP Helper"
$configDir = Join-Path $env:APPDATA $appName
$configPath = Join-Path $configDir "config.json"
$rdpPath = Join-Path $configDir "compute-server.rdp"
$defaultHost = ""
$defaultRdpHost = ""
$vpnCliCandidates = @(
    "C:\Program Files (x86)\Cisco\Cisco Secure Client\vpncli.exe",
    "C:\Program Files\Cisco\Cisco Secure Client\vpncli.exe",
    "C:\Program Files (x86)\Cisco\Cisco AnyConnect Secure Mobility Client\vpncli.exe",
    "C:\Program Files\Cisco\Cisco AnyConnect Secure Mobility Client\vpncli.exe"
)
$vpnUiCandidates = @(
    "C:\Program Files (x86)\Cisco\Cisco Secure Client\UI\csc_ui.exe",
    "C:\Program Files\Cisco\Cisco Secure Client\UI\csc_ui.exe",
    "C:\Program Files (x86)\Cisco\Cisco AnyConnect Secure Mobility Client\vpnui.exe",
    "C:\Program Files\Cisco\Cisco AnyConnect Secure Mobility Client\vpnui.exe"
)

function Find-VpnCli {
    foreach ($path in $vpnCliCandidates) {
        if (Test-Path -LiteralPath $path) {
            return $path
        }
    }
    return $null
}

function Find-VpnUi {
    foreach ($path in $vpnUiCandidates) {
        if (Test-Path -LiteralPath $path) {
            return $path
        }
    }
    return $null
}

function Protect-Text {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) {
        return ""
    }
    $secure = ConvertTo-SecureString $Text -AsPlainText -Force
    return ConvertFrom-SecureString $secure
}

function Unprotect-Text {
    param([string]$CipherText)
    if ([string]::IsNullOrWhiteSpace($CipherText)) {
        return ""
    }
    try {
        $secure = ConvertTo-SecureString $CipherText
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try {
            return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
        }
        finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
        }
    }
    catch {
        return ""
    }
}

function Load-Config {
    if (-not (Test-Path -LiteralPath $configPath)) {
        return [pscustomobject]@{
            VpnHost = $defaultHost
            Username = ""
            RememberPassword = $false
            PasswordCipher = ""
            CiscoAddressX = 0.49
            CiscoAddressY = 0.66
            CiscoConnectX = 0.86
            CiscoConnectY = 0.66
            LoginUsernameX = 0.58
            LoginUsernameY = 0.181
            LoginPasswordX = 0.58
            LoginPasswordY = 0.222
            LoginButtonX = 0.67
            LoginButtonY = 0.29
            RdpHost = $defaultRdpHost
            RdpUsername = ""
        }
    }

    try {
        $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
        return [pscustomobject]@{
            VpnHost = if ($config.VpnHost) { $config.VpnHost } else { $defaultHost }
            Username = if ($config.Username) { $config.Username } else { "" }
            RememberPassword = [bool]$config.RememberPassword
            PasswordCipher = if ($config.PasswordCipher) { $config.PasswordCipher } else { "" }
            CiscoAddressX = if ($null -ne $config.CiscoAddressX) { [double]$config.CiscoAddressX } else { 0.49 }
            CiscoAddressY = if ($null -ne $config.CiscoAddressY) { [double]$config.CiscoAddressY } else { 0.66 }
            CiscoConnectX = if ($null -ne $config.CiscoConnectX) { [double]$config.CiscoConnectX } else { 0.86 }
            CiscoConnectY = if ($null -ne $config.CiscoConnectY) { [double]$config.CiscoConnectY } else { 0.66 }
            LoginUsernameX = if ($null -ne $config.LoginUsernameX) { [double]$config.LoginUsernameX } else { 0.58 }
            LoginUsernameY = if ($null -ne $config.LoginUsernameY) { [double]$config.LoginUsernameY } else { 0.181 }
            LoginPasswordX = if ($null -ne $config.LoginPasswordX) { [double]$config.LoginPasswordX } else { 0.58 }
            LoginPasswordY = if ($null -ne $config.LoginPasswordY) { [double]$config.LoginPasswordY } else { 0.222 }
            LoginButtonX = if ($null -ne $config.LoginButtonX) { [double]$config.LoginButtonX } else { 0.67 }
            LoginButtonY = if ($null -ne $config.LoginButtonY) { [double]$config.LoginButtonY } else { 0.29 }
            RdpHost = if ($config.RdpHost) { $config.RdpHost } else { $defaultRdpHost }
            RdpUsername = if ($config.RdpUsername) { $config.RdpUsername } else { "" }
        }
    }
    catch {
        return [pscustomobject]@{
            VpnHost = $defaultHost
            Username = ""
            RememberPassword = $false
            PasswordCipher = ""
            CiscoAddressX = 0.49
            CiscoAddressY = 0.66
            CiscoConnectX = 0.86
            CiscoConnectY = 0.66
            LoginUsernameX = 0.58
            LoginUsernameY = 0.181
            LoginPasswordX = 0.58
            LoginPasswordY = 0.222
            LoginButtonX = 0.67
            LoginButtonY = 0.29
            RdpHost = $defaultRdpHost
            RdpUsername = ""
        }
    }
}

function Save-Config {
    param(
        [string]$VpnHost,
        [string]$Username,
        [bool]$RememberPassword,
        [string]$Password
    )

    if (-not (Test-Path -LiteralPath $configDir)) {
        New-Item -ItemType Directory -Path $configDir | Out-Null
    }

    $config = [pscustomobject]@{
        VpnHost = $VpnHost
        Username = $Username
        RememberPassword = $RememberPassword
        PasswordCipher = if ($RememberPassword) { Protect-Text $Password } else { "" }
        CiscoAddressX = $script:CiscoAddressX
        CiscoAddressY = $script:CiscoAddressY
        CiscoConnectX = $script:CiscoConnectX
        CiscoConnectY = $script:CiscoConnectY
        LoginUsernameX = $script:LoginUsernameX
        LoginUsernameY = $script:LoginUsernameY
        LoginPasswordX = $script:LoginPasswordX
        LoginPasswordY = $script:LoginPasswordY
        LoginButtonX = $script:LoginButtonX
        LoginButtonY = $script:LoginButtonY
        RdpHost = $script:RdpHost
        RdpUsername = $script:RdpUsername
    }

    $config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8
}

function Add-Log {
    param(
        [System.Windows.Forms.TextBox]$LogBox,
        [string]$Message
    )

    $timestamp = Get-Date -Format "HH:mm:ss"
    $LogBox.AppendText("[$timestamp] $Message`r`n")
}

function Set-ClipboardTextSafe {
    param([string]$Text)
    [System.Windows.Forms.Clipboard]::SetText($Text)
    Start-Sleep -Milliseconds 120
}

function Send-ClipboardPaste {
    param([string]$Text)
    Set-ClipboardTextSafe $Text
    [System.Windows.Forms.SendKeys]::SendWait("^a")
    Start-Sleep -Milliseconds 80
    [System.Windows.Forms.SendKeys]::SendWait("^v")
    Start-Sleep -Milliseconds 120
}

function Get-ActiveWindowTitle {
    $handle = [VpnHelperWin32]::GetForegroundWindow()
    $builder = New-Object System.Text.StringBuilder 512
    [void][VpnHelperWin32]::GetWindowText($handle, $builder, $builder.Capacity)
    return $builder.ToString()
}

function Test-IsCiscoLoginTitle {
    param([string]$Title)
    if ([string]::IsNullOrWhiteSpace($Title)) {
        return $false
    }
    return (
        ($Title -like "*Cisco Secure Client*") -and
        (
            $Title -like "*Login*" -or
            $Title -like "*asa-01*" -or
            $Title -match "\u767b\u5f55"
        ) -and
        ($Title -notlike "*|*")
    )
}

function Get-CiscoLoginWindowHandle {
    $handles = New-Object System.Collections.Generic.List[System.IntPtr]
    [VpnHelperWin32]::EnumWindows({
        param($handle, $lParam)
        if ([VpnHelperWin32]::IsWindowVisible($handle)) {
            $builder = New-Object System.Text.StringBuilder 512
            [void][VpnHelperWin32]::GetWindowText($handle, $builder, $builder.Capacity)
            $title = $builder.ToString()
            if (Test-IsCiscoLoginTitle $title) {
                $handles.Add($handle) | Out-Null
            }
        }
        return $true
    }, [IntPtr]::Zero) | Out-Null

    if ($handles.Count -gt 0) {
        return $handles[0]
    }
    return [IntPtr]::Zero
}

function Get-CiscoMainWindowHandle {
    $handles = New-Object System.Collections.Generic.List[System.IntPtr]
    [VpnHelperWin32]::EnumWindows({
        param($handle, $lParam)
        if ([VpnHelperWin32]::IsWindowVisible($handle)) {
            $builder = New-Object System.Text.StringBuilder 512
            [void][VpnHelperWin32]::GetWindowText($handle, $builder, $builder.Capacity)
            $title = $builder.ToString()
            if ($title -eq "Cisco Secure Client") {
                $handles.Add($handle) | Out-Null
            }
        }
        return $true
    }, [IntPtr]::Zero) | Out-Null

    if ($handles.Count -gt 0) {
        return $handles[$handles.Count - 1]
    }
    return [IntPtr]::Zero
}

function Click-CiscoConnectButton {
    param([System.Windows.Forms.TextBox]$LogBox)

    $handle = Get-CiscoMainWindowHandle
    if ($handle -eq [IntPtr]::Zero) {
        Add-Log $LogBox "Could not find the Cisco main window to click Connect."
        return $false
    }

    [void][VpnHelperWin32]::SetForegroundWindow($handle)
    Start-Sleep -Milliseconds 250

    return (Click-RelativeInWindow $handle $script:CiscoConnectX $script:CiscoConnectY)
}

function Click-RelativeInWindow {
    param(
        [System.IntPtr]$Handle,
        [double]$XRatio,
        [double]$YRatio
    )

    $rect = New-Object VpnHelperWin32+RECT
    if (-not [VpnHelperWin32]::GetWindowRect($Handle, [ref]$rect)) {
        return $false
    }

    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    $x = [int]($rect.Left + ($width * $XRatio))
    $y = [int]($rect.Top + ($height * $YRatio))

    [void][VpnHelperWin32]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 80
    [VpnHelperWin32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 80
    [VpnHelperWin32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    return $true
}

function Click-CiscoAddressField {
    param([System.Windows.Forms.TextBox]$LogBox)

    $handle = Get-CiscoMainWindowHandle
    if ($handle -eq [IntPtr]::Zero) {
        Add-Log $LogBox "Could not find the Cisco main window to fill the VPN address."
        return $false
    }

    [void][VpnHelperWin32]::SetForegroundWindow($handle)
    Start-Sleep -Milliseconds 250

    if (-not (Click-RelativeInWindow $handle $script:CiscoAddressX $script:CiscoAddressY)) {
        Add-Log $LogBox "Could not click the Cisco VPN address field."
        return $false
    }

    return $true
}

function Save-CiscoPointFromMouse {
    param(
        [string]$PointName,
        [System.Windows.Forms.TextBox]$LogBox,
        [System.Windows.Forms.TextBox]$HostText,
        [System.Windows.Forms.TextBox]$UserText,
        [System.Windows.Forms.CheckBox]$RememberCheck,
        [System.Windows.Forms.TextBox]$PasswordText
    )

    $handle = Get-CiscoMainWindowHandle
    if ($handle -eq [IntPtr]::Zero) {
        Add-Log $LogBox "Could not find the Cisco main window for calibration."
        return
    }

    $rect = New-Object VpnHelperWin32+RECT
    if (-not [VpnHelperWin32]::GetWindowRect($handle, [ref]$rect)) {
        Add-Log $LogBox "Could not read the Cisco window position for calibration."
        return
    }

    $point = New-Object VpnHelperWin32+POINT
    if (-not [VpnHelperWin32]::GetCursorPos([ref]$point)) {
        Add-Log $LogBox "Could not read the mouse position."
        return
    }

    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    if ($width -le 0 -or $height -le 0) {
        Add-Log $LogBox "Cisco window size looked invalid."
        return
    }

    $xRatio = [Math]::Round(($point.X - $rect.Left) / $width, 4)
    $yRatio = [Math]::Round(($point.Y - $rect.Top) / $height, 4)

    if ($xRatio -lt 0 -or $xRatio -gt 1 -or $yRatio -lt 0 -or $yRatio -gt 1) {
        Add-Log $LogBox "Mouse was not inside the Cisco main window. Calibration was not saved."
        return
    }

    if ($PointName -eq "address") {
        $script:CiscoAddressX = $xRatio
        $script:CiscoAddressY = $yRatio
        Add-Log $LogBox "Saved VPN address box position: $xRatio, $yRatio"
    }
    elseif ($PointName -eq "connect") {
        $script:CiscoConnectX = $xRatio
        $script:CiscoConnectY = $yRatio
        Add-Log $LogBox "Saved Connect button position: $xRatio, $yRatio"
    }

    Save-Config $HostText.Text.Trim() $UserText.Text.Trim() $RememberCheck.Checked $PasswordText.Text
}

function Save-LoginPointFromMouse {
    param(
        [string]$PointName,
        [System.Windows.Forms.TextBox]$LogBox,
        [System.Windows.Forms.TextBox]$HostText,
        [System.Windows.Forms.TextBox]$UserText,
        [System.Windows.Forms.CheckBox]$RememberCheck,
        [System.Windows.Forms.TextBox]$PasswordText
    )

    $handle = Get-CiscoLoginWindowHandle
    if ($handle -eq [IntPtr]::Zero) {
        Add-Log $LogBox "Could not find the Cisco login window for calibration."
        return
    }

    [void][VpnHelperWin32]::ShowWindow($handle, 3)
    Start-Sleep -Milliseconds 250

    $rect = New-Object VpnHelperWin32+RECT
    if (-not [VpnHelperWin32]::GetWindowRect($handle, [ref]$rect)) {
        Add-Log $LogBox "Could not read the login window position for calibration."
        return
    }

    $point = New-Object VpnHelperWin32+POINT
    if (-not [VpnHelperWin32]::GetCursorPos([ref]$point)) {
        Add-Log $LogBox "Could not read the mouse position."
        return
    }

    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    if ($width -le 0 -or $height -le 0) {
        Add-Log $LogBox "Login window size looked invalid."
        return
    }

    $xRatio = [Math]::Round(($point.X - $rect.Left) / $width, 4)
    $yRatio = [Math]::Round(($point.Y - $rect.Top) / $height, 4)

    if ($xRatio -lt 0 -or $xRatio -gt 1 -or $yRatio -lt 0 -or $yRatio -gt 1) {
        Add-Log $LogBox "Mouse was not inside the Cisco login window. Calibration was not saved."
        return
    }

    if ($PointName -eq "username") {
        $script:LoginUsernameX = $xRatio
        $script:LoginUsernameY = $yRatio
        Add-Log $LogBox "Saved login username position: $xRatio, $yRatio"
    }
    elseif ($PointName -eq "password") {
        $script:LoginPasswordX = $xRatio
        $script:LoginPasswordY = $yRatio
        Add-Log $LogBox "Saved login password position: $xRatio, $yRatio"
    }
    elseif ($PointName -eq "button") {
        $script:LoginButtonX = $xRatio
        $script:LoginButtonY = $yRatio
        Add-Log $LogBox "Saved login button position: $xRatio, $yRatio"
    }

    Save-Config $HostText.Text.Trim() $UserText.Text.Trim() $RememberCheck.Checked $PasswordText.Text
}

function Wait-ForCiscoLoginWindow {
    param(
        [int]$TimeoutSeconds,
        [System.Windows.Forms.TextBox]$LogBox
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $title = Get-ActiveWindowTitle
        if (Test-IsCiscoLoginTitle $title) {
            return $true
        }
        Start-Sleep -Milliseconds 500
    }

    Add-Log $LogBox "Login page is not the active window, so the helper did not type the username or password."
    return $false
}

function Fill-LoginFields {
    param(
        [string]$Username,
        [string]$Password,
        [System.Windows.Forms.TextBox]$LogBox,
        [bool]$RequireLoginWindow = $true
    )

    try {
        if ($RequireLoginWindow) {
            $loginHandle = Get-CiscoLoginWindowHandle
            if ($loginHandle -eq [IntPtr]::Zero) {
                Add-Log $LogBox "Cisco login page was not found. Nothing was typed."
                return
            }
        }
        else {
            $loginHandle = [VpnHelperWin32]::GetForegroundWindow()
        }

        [void][VpnHelperWin32]::SetForegroundWindow($loginHandle)
        [void][VpnHelperWin32]::ShowWindow($loginHandle, 3)
        Start-Sleep -Milliseconds 600

        Click-RelativeInWindow $loginHandle $script:LoginUsernameX $script:LoginUsernameY | Out-Null
        Send-ClipboardPaste $Username
        Click-RelativeInWindow $loginHandle $script:LoginPasswordX $script:LoginPasswordY | Out-Null
        Send-ClipboardPaste $Password
        Click-RelativeInWindow $loginHandle $script:LoginButtonX $script:LoginButtonY | Out-Null
        Add-Log $LogBox "Login fields sent. Enter the dynamic code manually when it appears."
    }
    catch {
        Add-Log $LogBox "Fill login failed: $($_.Exception.Message)"
    }
}

function Save-RdpSettings {
    param(
        [string]$RdpServer,
        [string]$Username,
        [System.Windows.Forms.TextBox]$LogBox
    )

    $script:RdpHost = $RdpServer
    $script:RdpUsername = $Username

    try {
        Save-Config $hostText.Text.Trim() $userText.Text.Trim() $rememberCheck.Checked $passwordText.Text
        Add-Log $LogBox "Remote Desktop settings saved."
    }
    catch {
        Add-Log $LogBox "Saving Remote Desktop settings failed: $($_.Exception.Message)"
    }
}

function Open-RemoteDesktop {
    param(
        [string]$RdpServer,
        [string]$Username,
        [System.Windows.Forms.TextBox]$LogBox
    )

    if ([string]::IsNullOrWhiteSpace($RdpServer)) {
        Add-Log $LogBox "Please enter the Remote Desktop server first."
        return
    }

    if (-not (Test-Path -LiteralPath $configDir)) {
        New-Item -ItemType Directory -Path $configDir | Out-Null
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("full address:s:$RdpServer")
    $lines.Add("screen mode id:i:2")
    $lines.Add("use multimon:i:0")
    $lines.Add("desktopwidth:i:1920")
    $lines.Add("desktopheight:i:1080")
    $lines.Add("session bpp:i:32")
    $lines.Add("prompt for credentials:i:1")
    $lines.Add("authentication level:i:2")
    $lines.Add("enablecredsspsupport:i:1")

    if (-not [string]::IsNullOrWhiteSpace($Username)) {
        $lines.Add("username:s:$Username")
    }

    $lines | Set-Content -LiteralPath $rdpPath -Encoding ASCII
    Start-Process -FilePath "mstsc.exe" -ArgumentList "`"$rdpPath`""
    Add-Log $LogBox "Remote Desktop opened for $RdpServer. Enter the compute-server password in the Windows prompt."
}

function Start-VpnConnection {
    param(
        [string]$VpnUiPath,
        [string]$VpnHost,
        [string]$Username,
        [string]$Password,
        [System.Windows.Forms.TextBox]$LogBox,
        [System.Windows.Forms.Button]$ConnectButton
    )

    $ConnectButton.Enabled = $false
    Add-Log $LogBox "Opening Cisco Secure Client..."

    try {
        $oldClipboard = $null
        if ([System.Windows.Forms.Clipboard]::ContainsText()) {
            $oldClipboard = [System.Windows.Forms.Clipboard]::GetText()
        }

        $process = Start-Process -FilePath $VpnUiPath -PassThru
        Start-Sleep -Seconds 2

        $shell = New-Object -ComObject WScript.Shell
        $activated = $false
        for ($i = 0; $i -lt 10; $i++) {
            if ($shell.AppActivate($process.Id) -or $shell.AppActivate("Cisco Secure Client")) {
                $activated = $true
                break
            }
            Start-Sleep -Milliseconds 500
        }

        if (-not $activated) {
            Add-Log $LogBox "Cisco opened, but the helper could not focus its window. Please click Cisco and press Connect there."
            return
        }

        if (Click-CiscoAddressField $LogBox) {
            Send-ClipboardPaste $VpnHost
            Add-Log $LogBox "VPN address filled."

            if (Click-CiscoConnectButton $LogBox) {
                Add-Log $LogBox "Clicked Connect."
            }
            else {
                Add-Log $LogBox "Connect still needs to be clicked manually."
            }
        }

        if (Wait-ForCiscoLoginWindow 20 $LogBox) {
            Fill-LoginFields $Username $Password $LogBox $true
        }

        if ($null -ne $oldClipboard) {
            Set-ClipboardTextSafe $oldClipboard
        }
        else {
            [System.Windows.Forms.Clipboard]::Clear()
        }
    }
    catch {
        Add-Log $LogBox "Connection helper failed: $($_.Exception.Message)"
    }
    finally {
        $ConnectButton.Enabled = $true
    }
}

$config = Load-Config
$vpnCliPath = Find-VpnCli
$vpnUiPath = Find-VpnUi
$script:CiscoAddressX = [double]$config.CiscoAddressX
$script:CiscoAddressY = [double]$config.CiscoAddressY
$script:CiscoConnectX = [double]$config.CiscoConnectX
$script:CiscoConnectY = [double]$config.CiscoConnectY
$script:LoginUsernameX = [double]$config.LoginUsernameX
$script:LoginUsernameY = [double]$config.LoginUsernameY
$script:LoginPasswordX = [double]$config.LoginPasswordX
$script:LoginPasswordY = [double]$config.LoginPasswordY
$script:LoginButtonX = [double]$config.LoginButtonX
$script:LoginButtonY = [double]$config.LoginButtonY
$script:RdpHost = $config.RdpHost
$script:RdpUsername = $config.RdpUsername

$form = New-Object System.Windows.Forms.Form
$form.Text = $appName
$form.StartPosition = "CenterScreen"
$form.Size = New-Object System.Drawing.Size(650, 700)
$form.MinimumSize = New-Object System.Drawing.Size(630, 680)
$form.Font = New-Object System.Drawing.Font("Segoe UI", 10)

$title = New-Object System.Windows.Forms.Label
$title.Text = "VPN and RDP Helper"
$title.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(24, 22)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Stores fixed login details; the dynamic code stays manual."
$subtitle.AutoSize = $true
$subtitle.ForeColor = [System.Drawing.Color]::DimGray
$subtitle.Location = New-Object System.Drawing.Point(27, 58)
$form.Controls.Add($subtitle)

$hostLabel = New-Object System.Windows.Forms.Label
$hostLabel.Text = "VPN address"
$hostLabel.AutoSize = $true
$hostLabel.Location = New-Object System.Drawing.Point(28, 100)
$form.Controls.Add($hostLabel)

$hostText = New-Object System.Windows.Forms.TextBox
$hostText.Text = $config.VpnHost
$hostText.Location = New-Object System.Drawing.Point(155, 96)
$hostText.Size = New-Object System.Drawing.Size(330, 28)
$form.Controls.Add($hostText)

$userLabel = New-Object System.Windows.Forms.Label
$userLabel.Text = "VPN username"
$userLabel.AutoSize = $true
$userLabel.Location = New-Object System.Drawing.Point(28, 140)
$form.Controls.Add($userLabel)

$userText = New-Object System.Windows.Forms.TextBox
$userText.Text = $config.Username
$userText.Location = New-Object System.Drawing.Point(155, 136)
$userText.Size = New-Object System.Drawing.Size(330, 28)
$form.Controls.Add($userText)

$passwordLabel = New-Object System.Windows.Forms.Label
$passwordLabel.Text = "VPN password"
$passwordLabel.AutoSize = $true
$passwordLabel.Location = New-Object System.Drawing.Point(28, 180)
$form.Controls.Add($passwordLabel)

$passwordText = New-Object System.Windows.Forms.TextBox
$passwordText.UseSystemPasswordChar = $true
$passwordText.Text = if ($config.RememberPassword) { Unprotect-Text $config.PasswordCipher } else { "" }
$passwordText.Location = New-Object System.Drawing.Point(155, 176)
$passwordText.Size = New-Object System.Drawing.Size(330, 28)
$form.Controls.Add($passwordText)

$rememberCheck = New-Object System.Windows.Forms.CheckBox
$rememberCheck.Text = "Save password for this Windows user"
$rememberCheck.Checked = $config.RememberPassword
$rememberCheck.AutoSize = $true
$rememberCheck.Location = New-Object System.Drawing.Point(155, 212)
$form.Controls.Add($rememberCheck)

$saveButton = New-Object System.Windows.Forms.Button
$saveButton.Text = "Save"
$saveButton.Location = New-Object System.Drawing.Point(155, 250)
$saveButton.Size = New-Object System.Drawing.Size(78, 34)
$form.Controls.Add($saveButton)

$connectButton = New-Object System.Windows.Forms.Button
$connectButton.Text = "Connect VPN"
$connectButton.Location = New-Object System.Drawing.Point(243, 250)
$connectButton.Size = New-Object System.Drawing.Size(104, 34)
$connectButton.Enabled = [bool]$vpnUiPath
$form.Controls.Add($connectButton)

$fillButton = New-Object System.Windows.Forms.Button
$fillButton.Text = "Fill Login"
$fillButton.Location = New-Object System.Drawing.Point(357, 250)
$fillButton.Size = New-Object System.Drawing.Size(82, 34)
$form.Controls.Add($fillButton)

$clearButton = New-Object System.Windows.Forms.Button
$clearButton.Text = "Clear"
$clearButton.Location = New-Object System.Drawing.Point(449, 250)
$clearButton.Size = New-Object System.Drawing.Size(60, 34)
$form.Controls.Add($clearButton)

$calibrateAddressButton = New-Object System.Windows.Forms.Button
$calibrateAddressButton.Text = "Set VPN Box"
$calibrateAddressButton.Location = New-Object System.Drawing.Point(155, 292)
$calibrateAddressButton.Size = New-Object System.Drawing.Size(110, 32)
$form.Controls.Add($calibrateAddressButton)

$calibrateConnectButton = New-Object System.Windows.Forms.Button
$calibrateConnectButton.Text = "Set Connect"
$calibrateConnectButton.Location = New-Object System.Drawing.Point(275, 292)
$calibrateConnectButton.Size = New-Object System.Drawing.Size(110, 32)
$form.Controls.Add($calibrateConnectButton)

$calibrateLoginUserButton = New-Object System.Windows.Forms.Button
$calibrateLoginUserButton.Text = "Set Login User"
$calibrateLoginUserButton.Location = New-Object System.Drawing.Point(155, 330)
$calibrateLoginUserButton.Size = New-Object System.Drawing.Size(120, 32)
$form.Controls.Add($calibrateLoginUserButton)

$calibrateLoginPassButton = New-Object System.Windows.Forms.Button
$calibrateLoginPassButton.Text = "Set Login Pass"
$calibrateLoginPassButton.Location = New-Object System.Drawing.Point(285, 330)
$calibrateLoginPassButton.Size = New-Object System.Drawing.Size(120, 32)
$form.Controls.Add($calibrateLoginPassButton)

$calibrateLoginButton = New-Object System.Windows.Forms.Button
$calibrateLoginButton.Text = "Set Login Btn"
$calibrateLoginButton.Location = New-Object System.Drawing.Point(415, 330)
$calibrateLoginButton.Size = New-Object System.Drawing.Size(120, 32)
$form.Controls.Add($calibrateLoginButton)

$calibrationLabel = New-Object System.Windows.Forms.Label
$calibrationLabel.Text = "Calibration: click a button, then hover over the target for 5 seconds."
$calibrationLabel.AutoSize = $true
$calibrationLabel.ForeColor = [System.Drawing.Color]::DimGray
$calibrationLabel.Location = New-Object System.Drawing.Point(28, 372)
$form.Controls.Add($calibrationLabel)

$rdpTitle = New-Object System.Windows.Forms.Label
$rdpTitle.Text = "Remote Desktop"
$rdpTitle.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$rdpTitle.AutoSize = $true
$rdpTitle.Location = New-Object System.Drawing.Point(28, 405)
$form.Controls.Add($rdpTitle)

$rdpHostLabel = New-Object System.Windows.Forms.Label
$rdpHostLabel.Text = "RDP server"
$rdpHostLabel.AutoSize = $true
$rdpHostLabel.Location = New-Object System.Drawing.Point(28, 442)
$form.Controls.Add($rdpHostLabel)

$rdpHostText = New-Object System.Windows.Forms.TextBox
$rdpHostText.Text = $config.RdpHost
$rdpHostText.Location = New-Object System.Drawing.Point(155, 438)
$rdpHostText.Size = New-Object System.Drawing.Size(330, 28)
$form.Controls.Add($rdpHostText)

$rdpUserLabel = New-Object System.Windows.Forms.Label
$rdpUserLabel.Text = "RDP username"
$rdpUserLabel.AutoSize = $true
$rdpUserLabel.Location = New-Object System.Drawing.Point(28, 482)
$form.Controls.Add($rdpUserLabel)

$rdpUserText = New-Object System.Windows.Forms.TextBox
$rdpUserText.Text = $config.RdpUsername
$rdpUserText.Location = New-Object System.Drawing.Point(155, 478)
$rdpUserText.Size = New-Object System.Drawing.Size(330, 28)
$form.Controls.Add($rdpUserText)

$saveRdpButton = New-Object System.Windows.Forms.Button
$saveRdpButton.Text = "Save RDP"
$saveRdpButton.Location = New-Object System.Drawing.Point(155, 520)
$saveRdpButton.Size = New-Object System.Drawing.Size(100, 34)
$form.Controls.Add($saveRdpButton)

$openRdpButton = New-Object System.Windows.Forms.Button
$openRdpButton.Text = "Open RDP"
$openRdpButton.Location = New-Object System.Drawing.Point(270, 520)
$openRdpButton.Size = New-Object System.Drawing.Size(100, 34)
$form.Controls.Add($openRdpButton)

$statusBox = New-Object System.Windows.Forms.TextBox
$statusBox.Multiline = $true
$statusBox.ReadOnly = $true
$statusBox.ScrollBars = "Vertical"
$statusBox.Location = New-Object System.Drawing.Point(28, 575)
$statusBox.Size = New-Object System.Drawing.Size(560, 58)
$statusBox.Anchor = "Left,Right,Bottom"
$form.Controls.Add($statusBox)

if ($vpnUiPath) {
    Add-Log $statusBox "Found Cisco app: $vpnUiPath"
}
else {
    Add-Log $statusBox "Cisco app was not found. Please check that Cisco Secure Client is installed."
}

$saveButton.Add_Click({
    try {
        Save-Config $hostText.Text.Trim() $userText.Text.Trim() $rememberCheck.Checked $passwordText.Text
        Add-Log $statusBox "Settings saved."
    }
    catch {
        Add-Log $statusBox "Save failed: $($_.Exception.Message)"
    }
})

$clearButton.Add_Click({
    $passwordText.Text = ""
    $rememberCheck.Checked = $false
    try {
        Save-Config $hostText.Text.Trim() $userText.Text.Trim() $false ""
        Add-Log $statusBox "Saved password cleared."
    }
    catch {
        Add-Log $statusBox "Clear failed: $($_.Exception.Message)"
    }
})

$saveRdpButton.Add_Click({
    Save-RdpSettings $rdpHostText.Text.Trim() $rdpUserText.Text.Trim() $statusBox
})

$openRdpButton.Add_Click({
    Save-RdpSettings $rdpHostText.Text.Trim() $rdpUserText.Text.Trim() $statusBox
    Open-RemoteDesktop $rdpHostText.Text.Trim() $rdpUserText.Text.Trim() $statusBox
})

$calibrateAddressButton.Add_Click({
    Add-Log $statusBox "Move the mouse to the center of the Cisco VPN address box. Capturing in 5 seconds..."
    $script:calibrationTimer = New-Object System.Windows.Forms.Timer
    $script:calibrationTimer.Interval = 5000
    $script:calibrationTimer.Add_Tick({
        $script:calibrationTimer.Stop()
        $script:calibrationTimer.Dispose()
        Save-CiscoPointFromMouse "address" $statusBox $hostText $userText $rememberCheck $passwordText
    })
    $script:calibrationTimer.Start()
})

$calibrateConnectButton.Add_Click({
    Add-Log $statusBox "Move the mouse to the center of the Cisco Connect button. Capturing in 5 seconds..."
    $script:calibrationTimer = New-Object System.Windows.Forms.Timer
    $script:calibrationTimer.Interval = 5000
    $script:calibrationTimer.Add_Tick({
        $script:calibrationTimer.Stop()
        $script:calibrationTimer.Dispose()
        Save-CiscoPointFromMouse "connect" $statusBox $hostText $userText $rememberCheck $passwordText
    })
    $script:calibrationTimer.Start()
})

$calibrateLoginUserButton.Add_Click({
    Add-Log $statusBox "Move the mouse to the center of the login username box. Capturing in 5 seconds..."
    $script:calibrationTimer = New-Object System.Windows.Forms.Timer
    $script:calibrationTimer.Interval = 5000
    $script:calibrationTimer.Add_Tick({
        $script:calibrationTimer.Stop()
        $script:calibrationTimer.Dispose()
        Save-LoginPointFromMouse "username" $statusBox $hostText $userText $rememberCheck $passwordText
    })
    $script:calibrationTimer.Start()
})

$calibrateLoginPassButton.Add_Click({
    Add-Log $statusBox "Move the mouse to the center of the login password box. Capturing in 5 seconds..."
    $script:calibrationTimer = New-Object System.Windows.Forms.Timer
    $script:calibrationTimer.Interval = 5000
    $script:calibrationTimer.Add_Tick({
        $script:calibrationTimer.Stop()
        $script:calibrationTimer.Dispose()
        Save-LoginPointFromMouse "password" $statusBox $hostText $userText $rememberCheck $passwordText
    })
    $script:calibrationTimer.Start()
})

$calibrateLoginButton.Add_Click({
    Add-Log $statusBox "Move the mouse to the center of the Login button. Capturing in 5 seconds..."
    $script:calibrationTimer = New-Object System.Windows.Forms.Timer
    $script:calibrationTimer.Interval = 5000
    $script:calibrationTimer.Add_Tick({
        $script:calibrationTimer.Stop()
        $script:calibrationTimer.Dispose()
        Save-LoginPointFromMouse "button" $statusBox $hostText $userText $rememberCheck $passwordText
    })
    $script:calibrationTimer.Start()
})

$fillButton.Add_Click({
    $username = $userText.Text.Trim()
    $password = $passwordText.Text

    if ([string]::IsNullOrWhiteSpace($username)) {
        Add-Log $statusBox "Please enter the VPN username first."
        return
    }
    if ([string]::IsNullOrEmpty($password)) {
        Add-Log $statusBox "Please enter the VPN password first."
        return
    }

    Add-Log $statusBox "Click the username field in the Cisco login page within 5 seconds."
    $script:fillTimer = New-Object System.Windows.Forms.Timer
    $script:fillTimer.Interval = 5000
    $script:fillTimer.Add_Tick({
        $script:fillTimer.Stop()
        $script:fillTimer.Dispose()
        Fill-LoginFields $username $password $statusBox $true
    })
    $script:fillTimer.Start()
})

$connectButton.Add_Click({
    $vpnHostValue = $hostText.Text.Trim()
    $username = $userText.Text.Trim()
    $password = $passwordText.Text

    if ([string]::IsNullOrWhiteSpace($vpnHostValue)) {
        Add-Log $statusBox "Please enter the VPN address first."
        return
    }
    if ([string]::IsNullOrWhiteSpace($username)) {
        Add-Log $statusBox "Please enter the VPN username first."
        return
    }
    if ([string]::IsNullOrEmpty($password)) {
        Add-Log $statusBox "Please enter the VPN password first."
        return
    }

    try {
        Save-Config $vpnHostValue $username $rememberCheck.Checked $password
        Start-VpnConnection $vpnUiPath $vpnHostValue $username $password $statusBox $connectButton
    }
    catch {
        Add-Log $statusBox "Connection failed: $($_.Exception.Message)"
        $connectButton.Enabled = $true
    }
})

[void]$form.ShowDialog()
