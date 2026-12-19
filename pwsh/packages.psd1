@{
    # winget packages. Scope: User (default) or Machine (needs elevation).
    # install-packages.ps1: missing -> install, outdated -> upgrade.
    WinGet = @(
        @{ Id = 'Helix.Helix' }                         # portable zip
        @{ Id = 'junegunn.fzf' }
        @{ Id = 'BurntSushi.ripgrep.MSVC' }
        @{ Id = 'ajeetdsouza.zoxide' }
        @{ Id = 'sharkdp.bat' }
        @{ Id = 'eza-community.eza' }
    )

    # PSGallery modules, CurrentUser scope. Version = NuGet range, optional.
    PSResource = @(
        @{ Name = 'Microsoft.WinGet.Client' }           # used by install-packages.ps1 itself
        @{ Name = 'PSFzf' }
        @{ Name = 'PSScriptAnalyzer' }
        @{ Name = 'Pester'; Version = '[5.0,6.0)' }
    )

    # GitHub release assets (not on winget/PSGallery). Dest: ~ = $HOME. Version kept in <Dest>/.release.
    # Verify: file inside the asset that must carry a valid Microsoft Authenticode signature.
    GitHubRelease = @(
        @{
            Repo   = 'PowerShell/PowerShellEditorServices'           # PowerShell language server (helix LSP)
            Asset  = 'PowerShellEditorServices.zip'
            Dest   = '~/.local/share/pses'
            Verify = 'PowerShellEditorServices/Start-EditorServices.ps1'
        }
    )

    # Known copies outside CurrentUser that are fine to keep (no duplicate warning).
    IgnoreDuplicates = @(
        @{ Name = 'Pester'; Version = '3.4.0' }          # Windows inbox, TrustedInstaller-owned
    )
}
