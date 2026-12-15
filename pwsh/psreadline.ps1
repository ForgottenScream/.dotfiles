# ~/.config/pwsh/psreadline.ps1  -- line editing (zsh: bindkey -v, HISTSIZE=0)

# ------------------------------------------------------------------ history: fully off
# Nothing to disk, nothing in the PSReadLine buffer (no up-arrow).
# Engine history keeps only the last command, in memory: prompt.ps1 reads its duration.
Set-PSReadLineOption -HistorySaveStyle SaveNothing
Set-PSReadLineOption -AddToHistoryHandler { param($line) $false }
$MaximumHistoryCount = 1
Set-PSReadLineOption -PredictionSource None     # predictions come from history; nothing to predict

# ------------------------------------------------------------------ vi mode
Set-PSReadLineOption -EditMode Vi
Set-PSReadLineOption -BellStyle None

# Cursor shape per mode (zsh zle-keymap-select): block in command, bar in insert.
Set-PSReadLineOption -ViModeIndicator Script -ViModeChangeHandler {
    param($mode)
    if ($mode -eq 'Command') { Write-Host -NoNewline "`e[2 q" }
    else                     { Write-Host -NoNewline "`e[6 q" }
}

# tn in insert mode = Esc (same as nvim init.lua). 't' waits briefly for 'n' (nvim: timeoutlen).
# Chords are case-sensitive: 'T' is untouched. Esc still works.
$global:ViEscapeTimeoutMs = 300
Set-PSReadLineKeyHandler -ViMode Insert -Chord 't' -BriefDescription 'ViEscapeTn' -ScriptBlock {
    $rl = [Microsoft.PowerShell.PSConsoleReadLine]
    $deadline = [datetime]::UtcNow.AddMilliseconds($global:ViEscapeTimeoutMs)
    while (-not [Console]::KeyAvailable -and [datetime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 10 }
    if (-not [Console]::KeyAvailable) { $rl::Insert('t'); return }

    $k = [Console]::ReadKey($true)
    if ($k.KeyChar -eq 'n' -and $k.Modifiers -eq 0) { $rl::ViCommandMode(); return }

    # not tn: keep the t, then replay the second key
    $rl::Insert('t')
    switch ($k.Key) {
        'Enter'     { $rl::AcceptLine() }
        'Backspace' { $rl::BackwardDeleteChar() }
        'Tab'       { $rl::MenuComplete() }
        'Escape'    { $rl::ViCommandMode() }
        default     { if (-not [char]::IsControl($k.KeyChar)) { $rl::Insert($k.KeyChar) } }
    }
}

# Ctrl+V = PSReadLine paste: inserts the clipboard in one go. WT's own paste sends keystrokes,
# which would trigger the tn handler above (wt.json unbinds ctrl+v so the key reaches pwsh).
Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+v' -Function Paste

# v in command mode = edit line in $VISUAL/$EDITOR (zsh edit-command-line). Explicit, it's the default.
Set-PSReadLineKeyHandler -ViMode Command -Chord 'v' -Function ViEditVisually

# Y in command mode = whole line to system clipboard (zsh vi-yank-clipboard).
# Lower-case y chords (yy, yw, ...) stay on PSReadLine's internal register.
Set-PSReadLineKeyHandler -ViMode Command -Chord 'Y' -BriefDescription 'YankLineToClipboard' -ScriptBlock {
    $line = $null; $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    Set-Clipboard -Value $line
}

# ------------------------------------------------------------------ completion
# Tab = menu completion (zsh compinit menu), not cycling.
Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Tab' -Function MenuComplete
