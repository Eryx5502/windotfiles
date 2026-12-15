param([string]$Uri)

if ($Uri -notmatch '^claudefocus:/*(mux|local)/(\d+)/(.+)$') { exit 1 }
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$domain, $paneId = $Matches[1], [int]$Matches[2]
$socket = [uri]::UnescapeDataString($Matches[3]).TrimEnd('/')

if ($domain -eq 'local') {
    $request = "local`t$paneId"
} else {
    # The socket the pane itself reported; only query it while it exists, so nothing can auto-start.
    if (-not (Test-Path -LiteralPath $socket)) { exit 1 }
    $env:WEZTERM_UNIX_SOCKET = $socket
    $panes = wezterm cli --no-auto-start list --format json | ConvertFrom-Json
    $pane = $panes | Where-Object pane_id -eq $paneId | Select-Object -First 1
    if (-not $pane) { exit 1 }
    $windows = @($panes | Where-Object workspace -eq $pane.workspace | ForEach-Object window_id | Sort-Object -Unique)
    $tabs = @($panes | Where-Object window_id -eq $pane.window_id | ForEach-Object tab_id | Select-Object -Unique)
    $request = ($domain, $pane.workspace, ([array]::IndexOf($windows, $pane.window_id) + 1),
        ([array]::IndexOf($tabs, $pane.tab_id) + 1), $pane.left_col, $pane.top_row) -join "`t"
}

# Picked up by the update-status handler in ~/.wezterm.lua.
Set-Content -Path (Join-Path $env:TEMP 'wezterm-focus-request') -Value $request -NoNewline

# The process a toast click launches holds the foreground right; wezterm-gui itself would only flash.
Add-Type -Namespace Win32 -Name Fg -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(int pid);
'@
[Win32.Fg]::AllowSetForegroundWindow(-1) | Out-Null
$gui = Get-Process wezterm-gui -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
if ($gui) {
    if ([Win32.Fg]::IsIconic($gui.MainWindowHandle)) { [Win32.Fg]::ShowWindow($gui.MainWindowHandle, 9) | Out-Null }
    [Win32.Fg]::SetForegroundWindow($gui.MainWindowHandle) | Out-Null
}
