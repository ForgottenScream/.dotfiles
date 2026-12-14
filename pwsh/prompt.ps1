# ~/.config/pwsh/prompt.ps1  -- two-line prompt, Purification-inspired
#
#   (blank line)
#   ~\some\path  g:<user> rw  ex:<user>  vm:2  ✗ 1  4.1s
#   >                                   (# in red when elevated)

# ------------------------------------------------------------------ settings (override in local.ps1)
$global:PromptAdminPattern   = '-admin|breakglass'   # account names shown in red
$global:PromptSlowSeconds    = 2                     # show duration at/above this
$global:PromptVmCacheSeconds = 30                    # Get-VM is slow: cache the count

# ------------------------------------------------------------------ state
$global:__PromptState = @{ LastHistoryId = 0; VmCheckedAt = [datetime]::MinValue; VmRunning = 0 }
$global:__PromptElevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)

# blank line + 2 prompt lines: PSReadLine must redraw all of them (Ctrl+L, resize)
Set-PSReadLineOption -ExtraPromptLineCount 2

function global:prompt {
    # capture first: any command below overwrites $? and $LASTEXITCODE
    $ok   = $?
    $code = $global:LASTEXITCODE

    $s   = $global:__PromptState
    $fg  = $PSStyle.Foreground
    $r   = $PSStyle.Reset
    $b   = $PSStyle.Bold
    $seg = [System.Collections.Generic.List[string]]::new()

    # -------------------------------------------------- path (~ for $HOME)
    $path = $PWD.Path
    if ($PWD.Provider.Name -eq 'FileSystem') {
        $path = $PWD.ProviderPath
        if ($path.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) { $path = '~' + $path.Substring($HOME.Length) }
    }
    $seg.Add("$($fg.White)$path$r")

    # -------------------------------------------------- Graph (only if module already loaded: never autoload)
    if (Get-Module Microsoft.Graph.Authentication) {
        $ctx = Get-MgContext
        if ($ctx) {
            $who = if ($ctx.AuthType -eq 'AppOnly') { "app:$($ctx.AppName)" } else { ($ctx.Account -split '@')[0] }
            $col = if ($who -match $global:PromptAdminPattern) { $fg.Red } else { $fg.Green }
            $rw  = if ($ctx.Scopes -match 'ReadWrite') { " $($fg.Red)${b}rw$r" } else { '' }
            $seg.Add("$($fg.Cyan)g:$col$who$r$rw")
        }
    }

    # -------------------------------------------------- Exchange Online / Purview (IPPS)
    if (Get-Module ExchangeOnlineManagement) {
        foreach ($ci in @(Get-ConnectionInformation | Where-Object State -eq 'Connected')) {
            $tag = if ($ci.IsEopSession) { 'ipp' } else { 'ex' }
            $who = ($ci.UserPrincipalName -split '@')[0]
            $col = if ($who -match $global:PromptAdminPattern) { $fg.Red } else { $fg.Green }
            $seg.Add("$($fg.Cyan)${tag}:$col$who$r")
        }
    }

    # -------------------------------------------------- running VMs (cached)
    if (((Get-Date) - $s.VmCheckedAt).TotalSeconds -ge $global:PromptVmCacheSeconds) {
        $s.VmCheckedAt = Get-Date
        $s.VmRunning = if (Get-Command Get-VM -ErrorAction Ignore) {
            @(Get-VM -ErrorAction Ignore | Where-Object State -eq 'Running').Count
        } else { 0 }
    }
    if ($s.VmRunning) { $seg.Add("$($fg.Magenta)vm:$($s.VmRunning)$r") }

    # -------------------------------------------------- last command: failure + duration
    # Only for a new history entry, so an empty Enter doesn't repeat the old result.
    $h = Get-History -Count 1
    if ($h -and $h.Id -ne $s.LastHistoryId) {
        $s.LastHistoryId = $h.Id
        if (-not $ok) {
            $seg.Add("$($fg.Red)`u{2717}$(if ($code) { " $code" })$r")
        }
        if ($h.Duration.TotalSeconds -ge $global:PromptSlowSeconds) {
            $seg.Add("$($fg.Yellow)$('{0:N1}s' -f $h.Duration.TotalSeconds)$r")
        }
    }

    # -------------------------------------------------- assemble
    $arrow = if ($global:__PromptElevated) { "$($fg.Red)$b#$r" } else { "$($fg.Blue)$b>$r" }
    # `e[6 q = bar cursor for the new line (vi insert mode)
    "`e[6 q`n" + ($seg -join '  ') + "`n$arrow "
}
