param(
    [Parameter(Mandatory)][string]$Title,
    [Parameter(Mandatory)][string]$Text,
    [string]$Sound = 'Default'
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Import-Module BurntToast

$location = $null
$launch = $null

$paneId = $env:WEZTERM_PANE
if ($paneId) {
    # Panes of the GUI's own local domain see a gui-sock-<pid> socket; mux server panes see "sock".
    $domain = if ($env:WEZTERM_UNIX_SOCKET -match '[\\/]sock$') { 'mux' } else { 'local' }
    $launch = "claudefocus:$domain/$paneId/" + [uri]::EscapeDataString($env:WEZTERM_UNIX_SOCKET)
    try {
        $panes = wezterm cli --no-auto-start list --format json 2>$null | ConvertFrom-Json
        $pane = $panes | Where-Object pane_id -eq ([int]$paneId) | Select-Object -First 1
        if ($pane) {
            # Claude Code titles its pane "<status glyph> <session title>".
            $location = $pane.title -replace '^[^\p{L}\p{N}]+', ''
            if (-not $location) {
                $tabs = @($panes | Where-Object window_id -eq $pane.window_id | ForEach-Object tab_id | Select-Object -Unique)
                $location = "$($pane.workspace) · tab $([array]::IndexOf($tabs, $pane.tab_id) + 1)"
            }
        }
    } catch { }
}

$bindingArgs = @{
    Children        = @($Title, $Text) | ForEach-Object { New-BTText -Text $_ }
    AppLogoOverride = New-BTImage -Source (Join-Path $HOME 'icons\clawd.png') -AppLogoOverride -Crop Circle
}
if ($location) { $bindingArgs.Attribution = $location }
$binding = New-BTBinding @bindingArgs
$contentArgs = @{
    Visual = New-BTVisual -BindingGeneric $binding
    Audio  = New-BTAudio -Source "ms-winsoundevent:Notification.$Sound"
}
if ($launch) {
    $contentArgs.Launch = $launch
    $contentArgs.ActivationType = 'Protocol'
}
Submit-BTNotification -Content (New-BTContent @contentArgs)
