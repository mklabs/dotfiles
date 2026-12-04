# Removes the coreutils installer section from the current PowerShell profile.
# The installer re-injects it on every winget upgrade; run this afterwards.
# https://github.com/microsoft/coreutils

function coreutils-detach {
  param(
    [string]$Path = $PROFILE.CurrentUserCurrentHost
  )

  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
    Write-Error "Profile not found: $Path"
    return
  }

  $marker = '60b36fc6-2d59-49df-be51-28dd2f4c3c9a'
  $text = Get-Content -LiteralPath $Path -Raw
  if (-not $text) {
    $text = ''
  }
  $count = ([regex]::Matches($text, [regex]::Escape($marker))).Count

  if ($count -eq 0) {
    Write-Host "No coreutils section in $Path"
    return
  }
  if ($count -ne 2) {
    Write-Error "Invalid coreutils section markers in $Path (found $count)"
    return
  }

  $rx = "(?s)(\r?\n)*[^\r\n]*$([regex]::Escape($marker))[^\r\n]*\r?\n.*?\r?\n[^\r\n]*$([regex]::Escape($marker))[^\r\n]*(\r?\n)*"
  $text = [regex]::Replace($text, $rx, "`r`n`r`n", 1).Trim("`r", "`n") + "`r`n"
  [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
  Write-Host "Detached coreutils section from $Path"
}
