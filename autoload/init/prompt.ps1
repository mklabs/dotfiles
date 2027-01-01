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
Import-Module Terminal-Icons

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
Import-Module PSFzf
Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+f' -PSReadlineChordReverseHistory 'Ctrl+r'

