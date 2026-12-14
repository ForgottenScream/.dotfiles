# ~/.config/pwsh/profile.ps1  (deployed by install.ps1, loaded by the $PROFILE stub)

# ------------------------------------------------------------------ parts, in order
# Missing files are skipped; a broken part warns instead of killing the shell.
foreach ($part in 'env', 'psreadline', 'prompt', 'aliases', 'tools') {
    $file = Join-Path $PSScriptRoot "$part.ps1"
    if (-not (Test-Path $file)) { continue }
    try   { . $file }
    catch { Write-Warning "profile: $part.ps1 failed: $($_.Exception.Message)" }
}

# ------------------------------------------------------------------ local overlay (never in repo)
# $env:PWSH_LOCAL > $env:OneDriveCommercial\Projects\pwsh-local > ~/.config/pwsh
$PwshLocal = @(
    $env:PWSH_LOCAL
    if ($env:OneDriveCommercial) { Join-Path $env:OneDriveCommercial 'Projects' 'pwsh-local' }
    $PSScriptRoot
) | Where-Object { $_ -and (Test-Path (Join-Path $_ 'local.ps1')) } | Select-Object -First 1

if ($PwshLocal) {
    try   { . (Join-Path $PwshLocal 'local.ps1') }
    catch { Write-Warning "profile: local.ps1 failed: $($_.Exception.Message)" }
}
