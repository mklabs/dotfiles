# Prompt

## Starship
# https://starship.rs
# https://github.com/starship/starship
if (-not $env:STARSHIP_CONFIG) {
  $starshipDir = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..\..\starship'))
  $defaultFlavor = 'pill-right'
  $defaultFile = [System.IO.Path]::Combine($starshipDir, 'default')
  if ([System.IO.File]::Exists($defaultFile)) {
    $savedFlavor = [System.IO.File]::ReadAllText($defaultFile).Trim()
    if ($savedFlavor) { $defaultFlavor = $savedFlavor }
  }
  $starshipConfig = [System.IO.Path]::Combine($starshipDir, "$defaultFlavor.toml")
  if (-not [System.IO.File]::Exists($starshipConfig)) {
    $starshipConfig = [System.IO.Path]::Combine($starshipDir, 'pill-right.toml')
  }
  $env:STARSHIP_CONFIG = $starshipConfig
  Remove-Variable starshipDir, defaultFlavor, defaultFile, savedFlavor, starshipConfig -ErrorAction SilentlyContinue
}
Invoke-Expression (_Get-GeneratedScript -Name 'starship-init' -Command 'starship' -Arguments @('init', 'powershell', '--print-full-init'))

# https://learn.microsoft.com/en-us/windows/terminal/tutorials/new-tab-same-directory
function Invoke-Starship-PreCommand {
  $loc = $executionContext.SessionState.Path.CurrentLocation;
  $prompt = "$([char]27)]9;12$([char]7)"
  if ($loc.Provider.Name -eq "FileSystem")
  {
    $prompt += "$([char]27)]9;9;`"$($loc.ProviderPath)`"$([char]27)\"
  }
  $host.ui.Write($prompt)
}

# Icons
# https://github.com/devblackops/Terminal-Icons
# Preload only the format file so file icons work immediately; the module itself
# auto-loads on the first formatted file listing.
$terminalIconsRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..\..\Modules\Terminal-Icons'))
if ([System.IO.Directory]::Exists($terminalIconsRoot)) {
  $terminalIconsDirs = [System.IO.Directory]::GetDirectories($terminalIconsRoot)
  $terminalIconsVersion = if ($terminalIconsDirs.Count -eq 1) {
    $terminalIconsDirs[0]
  } else {
    $terminalIconsDirs | Sort-Object { [version][System.IO.Path]::GetFileName($_) } -Descending | Select-Object -First 1
  }
  if ($terminalIconsVersion) {
    $terminalIconsFormat = [System.IO.Path]::Combine($terminalIconsVersion, 'Terminal-Icons.format.ps1xml')
    if ([System.IO.File]::Exists($terminalIconsFormat)) {
      Update-FormatData -PrependPath $terminalIconsFormat
    }
  }
}
Remove-Variable terminalIconsRoot, terminalIconsVersion, terminalIconsFormat -ErrorAction SilentlyContinue

# PSReadLine
# https://github.com/PowerShell/PSReadLine
Set-PSReadLineOption -EditMode Emacs

# Prediction needs a terminal. With redirected output (CI, captured scripts)
# PSReadLine warns that virtual terminal processing is unavailable, so only
# enable it for an interactive console.
if (-not [Console]::IsOutputRedirected) {
  Set-PSReadLineOption -PredictionSource History
  Set-PSReadLineOption -PredictionViewStyle ListView
}

# Fzf
# https://github.com/junegunn/fzf
# https://github.com/kelleyma49/PSFzf
# Register lazy key handlers so PSFzf only loads on first use.
Set-PSReadLineKeyHandler -Key Ctrl+f -BriefDescription 'Fzf Provider Select' -Description 'Run fzf for current provider based on current token' -ScriptBlock {
  Import-Module PSFzf
  Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+f' -PSReadlineChordReverseHistory 'Ctrl+r'
  & (Get-Module PSFzf) { Invoke-FzfPsReadlineHandlerProvider }
}
Set-PSReadLineKeyHandler -Key Ctrl+r -BriefDescription 'Fzf Reverse History Select' -Description 'Run fzf to search through PSReadline history' -ScriptBlock {
  Import-Module PSFzf
  Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+f' -PSReadlineChordReverseHistory 'Ctrl+r'
  & (Get-Module PSFzf) { Invoke-FzfPsReadlineHandlerHistory }
}

