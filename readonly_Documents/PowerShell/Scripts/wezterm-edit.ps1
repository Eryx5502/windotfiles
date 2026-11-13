# Open text files in nvim inside the current wezterm window.
#   e <file>...              -> new tab (default)
#   e -Right <file>...       -> vertical split (pane on the right)
#   e -Down  <file>...       -> horizontal split (pane on the bottom)
#   e -Percent 40 -Right f   -> split sized to 40% of the parent
#   e -Editor code f.md      -> override editor (default: nvim)
function e {
    [CmdletBinding(DefaultParameterSetName = 'Tab')]
    param(
        [Parameter(ParameterSetName = 'SplitRight')][switch]$Right,
        [Parameter(ParameterSetName = 'SplitDown')][switch]$Down,
        [int]$Percent,
        [string]$Editor = 'nvim',
        [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)][string[]]$Path
    )

    if (-not (Get-Command wezterm -ErrorAction SilentlyContinue)) {
        Write-Error "wezterm not found on PATH"
        return
    }

    $cwd = (Get-Location).Path

    $wezArgs = switch ($PSCmdlet.ParameterSetName) {
        'SplitRight' {
            $a = @('cli', '--no-auto-start', 'split-pane', '--right', '--cwd', $cwd)
            if ($Percent) { $a += @('--percent', $Percent) }
            $a
        }
        'SplitDown' {
            $a = @('cli', '--no-auto-start', 'split-pane', '--bottom', '--cwd', $cwd)
            if ($Percent) { $a += @('--percent', $Percent) }
            $a
        }
        default {
            @('cli', '--no-auto-start', 'spawn', '--cwd', $cwd)
        }
    }

    $wezArgs += '--'
    $wezArgs += $Editor
    $wezArgs += $Path

    # wezterm cli forwards its environment to the new pane; Claude Code's session
    # markers there make any claude started in it a child that saves no transcript.
    $hidden = @{}
    Get-ChildItem Env: | Where-Object {
        ($_.Name -like 'CLAUDE*' -or $_.Name -eq 'AI_AGENT') -and
        $_.Name -ne 'CLAUDE_CODE_FORCE_SESSION_PERSISTENCE' -and
        -not [Environment]::GetEnvironmentVariable($_.Name, 'User')
    } | ForEach-Object { $hidden[$_.Name] = $_.Value }
    $sock = $env:WEZTERM_UNIX_SOCKET
    if ($sock -and -not (Test-Path -LiteralPath $sock)) { $hidden['WEZTERM_UNIX_SOCKET'] = $sock }

    try {
        foreach ($name in $hidden.Keys) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }
        & wezterm @wezArgs
    }
    finally {
        foreach ($name in $hidden.Keys) { Set-Item "Env:$name" $hidden[$name] }
    }
}
