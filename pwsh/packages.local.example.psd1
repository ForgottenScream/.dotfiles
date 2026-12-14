@{
    # Copy to the overlay folder as packages.local.psd1 (not tracked). Merged after packages.psd1.
    # Overlay folder: $env:PWSH_LOCAL > $env:OneDriveCommercial\Projects\pwsh-local > ~/.config/pwsh
    WinGet = @()

    PSResource = @(
        @{ Name = 'Microsoft.Graph.Authentication'; Version = '[2.42.0]' }
        @{ Name = 'Microsoft.Graph.Users'; Version = '[2.42.0]' }
        @{ Name = 'ExchangeOnlineManagement'; Version = '[3.11.1,)' }
    )
}
