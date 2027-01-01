# Prompt

## Starship
# https://starship.rs
# https://github.com/starship/starship
if (-not $env:STARSHIP_CONFIG) {
  $starshipDir = Join-Path $PSScriptRoot '..\..\starship'
  $defaultFlavor = 'pill-right'
  $defaultFile = Join-Path $starshipDir 'default'
  if (Test-Path -LiteralPath $defaultFile) {
    $savedFlavor = (Get-Content -LiteralPath $defaultFile -Raw).Trim()
    if ($savedFlavor) { $defaultFlavor = $savedFlavor }
  }
  $starshipConfig = Join-Path $starshipDir "$defaultFlavor.toml"
  if (-not (Test-Path -LiteralPath $starshipConfig)) {
    $starshipConfig = Join-Path $starshipDir 'pill-right.toml'
  }
  $env:STARSHIP_CONFIG = (Resolve-Path -LiteralPath $starshipConfig).Path
  Remove-Variable starshipDir, defaultFlavor, defaultFile, savedFlavor, starshipConfig -ErrorAction SilentlyContinue
}
Invoke-Expression (_Get-GeneratedScript -Name 'starship-init' -Command 'starship' -Arguments @('init', 'powershell', '--print-full-init'))
Invoke-Expression (_Get-GeneratedScript -Name 'starship-completions' -Command 'starship' -Arguments @('completions', 'power-shell'))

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
$terminalIconsRoot = Join-Path $PSScriptRoot '..\..\Modules\Terminal-Icons'
if (Test-Path -LiteralPath $terminalIconsRoot) {
  $terminalIconsVersion = Get-ChildItem -LiteralPath $terminalIconsRoot -Directory | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
  if ($terminalIconsVersion) {
    $terminalIconsFormat = Join-Path $terminalIconsVersion.FullName 'Terminal-Icons.format.ps1xml'
    if (Test-Path -LiteralPath $terminalIconsFormat) {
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

