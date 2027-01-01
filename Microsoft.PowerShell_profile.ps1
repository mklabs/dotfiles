
$bUseDebug = (-not [string]::IsNullOrEmpty($env:DEBUG_PWSH))

$Directories = @(
  'autoload/init'
  'autoload/completions'
  'autoload/utils'
  'autoload/after'
)

$Scripts = foreach ($Dir in $Directories) {
  $DirPath = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot $Dir))
  if ([System.IO.Directory]::Exists($DirPath)) {
    $Entries = [System.IO.Directory]::GetFiles($DirPath, '*.ps1')
    [Array]::Sort($Entries, [System.StringComparer]::OrdinalIgnoreCase)
    $Entries
  }
}

if (-not $bUseDebug) {
  foreach ($Script in $Scripts) {
    . $Script
  }
} else {
  foreach ($Script in $Scripts) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    . $Script
    $sw.Stop()

    # show milliseconds with 3 decimal places
    $ms = '{0:N3}' -f ($sw.Elapsed.TotalMilliseconds)
    Write-Output "... Loaded $Script in $ms ms"
  }
}

# Simpler one line version (but does not display debug info with $DEBUG_PWSH env variable)
#
# [System.IO.Directory]::GetFiles((Join-Path $PSScriptRoot 'autoload/init'), '*.ps1') | ForEach-Object { . $_ }
# [System.IO.Directory]::GetFiles((Join-Path $PSScriptRoot 'autoload/completions'), '*.ps1') | ForEach-Object { . $_ }
# [System.IO.Directory]::GetFiles((Join-Path $PSScriptRoot 'autoload/utils'), '*.ps1') | ForEach-Object { . $_ }
# [System.IO.Directory]::GetFiles((Join-Path $PSScriptRoot 'autoload/after'), '*.ps1') | ForEach-Object { . $_ }
