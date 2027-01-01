# For:
# jt            # pick and cd
# jt brew       # filtered pick
# jt list       # recency listing
# jt root       # workspace root
# jt -          # previous directory
#
# Loaded on first use so startup does not run just. The generated functions are
# defined globally; the bootstrap function and completer are replaced once loaded.

function _jt-load {
  param([switch]$Quiet)

  $justfile = 'E:/Projects/Temp/temp/justfile'
  if (-not (Get-Command just -ErrorAction SilentlyContinue)) {
    if (-not $Quiet) { Write-Error "jt: 'just' was not found on PATH" }
    return $false
  }
  if (-not (Test-Path -LiteralPath $justfile -PathType Leaf)) {
    if (-not $Quiet) { Write-Error "jt: justfile not found: $justfile" }
    return $false
  }

  $generated = & just --justfile $justfile try init --powershell | Out-String
  $exitCode = $LASTEXITCODE
  if ($exitCode -ne 0 -or [string]::IsNullOrWhiteSpace($generated)) {
    if (-not $Quiet) { Write-Error "jt: failed to initialize from $justfile (just exited $exitCode)" }
    return $false
  }

  $code = $generated -replace '(?m)^function\s+', 'function global:'
  Invoke-Expression $code
  Remove-Item Function:\_jt-load -ErrorAction SilentlyContinue
  return $true
}

function jt {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)

  if (-not (_jt-load)) {
    $global:LASTEXITCODE = 1
    return
  }
  & jt @Rest
}

Register-ArgumentCompleter -CommandName jt -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__jtCompleterBusy) { return }
  $global:__jtCompleterBusy = $true
  try {
    if (-not (_jt-load -Quiet)) { return }
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __jtCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}
