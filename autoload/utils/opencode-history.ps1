# opencode-history.ps1 — search opencode prompt history with fzf
#
# OpenCode stores the TUI prompt input history (up/down arrow) as JSONL in:
#
#   ~/.local/state/opencode/prompt-history.jsonl
#   ($XDG_STATE_HOME/opencode/prompt-history.jsonl, with a
#   %LOCALAPPDATA%\opencode fallback on older setups)
#
# Each line is one JSON object. Since OpenCode V2 the shape is:
#
#   { "text": "...", "files": [...], "agents": [...], "skills": [...],
#     "pasted": [...], "mode": "normal|shell" }
#
# V1 used "input" instead of "text"; both are accepted. Prompts may contain
# newlines, so entries are fed to fzf NUL-delimited (--read0) to keep each
# prompt a single item. Newest entries are appended last, capped at 50.
#
# Functions:
#
# och   — Standalone: fuzzy-search past opencode prompts with fzf and print the
#         selected prompt to stdout. `-Copy` copies it to the clipboard.
#         `-Query <text>` seeds the fzf query. `-NoShell` hides shell-mode
#         entries.
#
# Invoke-FzfOpencodeHistory — PSReadLine handler: opens fzf over past prompts,
#         prefilled with the current input, and replaces the buffer with the
#         selected prompt. Bound to Ctrl+Alt+O (like Ctrl+R for shell history).

function Get-OpencodeHistoryPath {
  $candidates = @()
  if ($env:XDG_STATE_HOME) { $candidates += Join-Path $env:XDG_STATE_HOME "opencode\prompt-history.jsonl" }
  $candidates += Join-Path $HOME ".local\state\opencode\prompt-history.jsonl"
  if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA "opencode\prompt-history.jsonl" }

  foreach ($candidate in $candidates) {
    if (Test-Path -LiteralPath $candidate) { return $candidate }
  }
  return $null
}

function Get-OpencodeHistory {
  [CmdletBinding()]
  param(
    [switch]$ExcludeShell
  )

  $path = Get-OpencodeHistoryPath
  if (-not $path) { return }

  $entries = @(Get-Content -LiteralPath $path -Encoding utf8 | ForEach-Object {
    try { $_ | ConvertFrom-Json } catch { $null }
  })

  $result = [System.Collections.Generic.List[object]]::new()
  $previous = $null
  for ($i = $entries.Count - 1; $i -ge 0; $i--) {
    $entry = $entries[$i]
    if (-not $entry) { continue }

    # V2 renamed `input` to `text`; fall back so old lines still parse.
    $text = if (-not [string]::IsNullOrWhiteSpace($entry.text)) { $entry.text } else { $entry.input }
    if ([string]::IsNullOrWhiteSpace($text)) { continue }
    if ($ExcludeShell -and $entry.mode -eq "shell") { continue }
    if ($text -eq $previous) { continue }
    $previous = $text
    $result.Add([pscustomobject]@{ Text = $text; Mode = $entry.mode })
  }

  $result
}

function Get-OpencodeHistorySpaceBelow {
  $windowHeight = [Console]::WindowHeight
  $windowTop = [Console]::WindowTop
  $cursorY = [Console]::CursorTop
  $windowHeight - ($cursorY - $windowTop)
}

# Run fzf over the entries and return the selected prompt (or $null).
# Input and output are NUL-delimited so multi-line prompts stay one item.
function Select-OpencodeHistoryEntry {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory)][object[]]$Entries,
    [string]$Query,
    [string[]]$ExtraArgs = @()
  )

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = "fzf"
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $false
  $psi.RedirectStandardInput = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $psi.StandardInputEncoding = [System.Text.Encoding]::UTF8
  $psi.WorkingDirectory = $PWD.Path

  $fzfArgs = @(
    '--read0', '--print0', '--no-multi-line',
    '--layout=reverse', '--border', '--height=40%', '--inline-info', '--bind=ctrl-r:toggle-sort'
  ) + $ExtraArgs
  foreach ($arg in $fzfArgs) { $psi.ArgumentList.Add($arg) }
  if ($Query) {
    $psi.ArgumentList.Add('--query')
    $psi.ArgumentList.Add($Query)
  }

  $process = New-Object System.Diagnostics.Process
  $process.StartInfo = $psi
  $process.Start() | Out-Null

  $stdin = $process.StandardInput
  foreach ($entry in $Entries) { $stdin.Write($entry.Text + "`0") }
  $stdin.Close()

  $output = $process.StandardOutput.ReadToEnd()
  $process.WaitForExit()

  ($output -split "`0") | Where-Object { $_ } | Select-Object -First 1
}

function Invoke-FzfOpencodeHistory {
  <#
  .SYNOPSIS
    Fuzzy-search opencode prompt history with fzf and replace the current input.
  #>
  [CmdletBinding()]
  param()

  $line = $null
  $cursor = $null
  [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
  $currentPrompt = $line.Substring(0, $cursor)

  $entries = Get-OpencodeHistory
  if ($entries.Count -eq 0) { return }

  try {
    $originalPromptY = [Console]::CursorTop
    $savedCursorX = [Console]::CursorLeft

    # skip a line to make room for fzf's UI
    [Console]::WriteLine()

    $spaceBelow = Get-OpencodeHistorySpaceBelow
    $minHeight = 15
    $scrollLines = 0
    if ($spaceBelow -lt $minHeight) {
      $scrollLines = $minHeight - $spaceBelow
    }

    $selected = Select-OpencodeHistoryEntry -Entries $entries -Query $currentPrompt

    # Restore cursor to original position
    [Console]::CursorTop = $originalPromptY - $scrollLines
    [Console]::CursorLeft = $savedCursorX

    if ($selected) {
      # Replace entire line with the selected prompt
      [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, $selected)
    }
  }
  catch {
    Write-Debug "Opencode history fzf failed: $_"
  }
}

function Show-OchUsage {
  Write-Host "och - fuzzy-search opencode prompt history with fzf"
  Write-Host ""
  Write-Host "Usage: och [-Query <text>] [-Copy] [-NoShell] [--help]"
  Write-Host ""
  Write-Host "  (no flags)      pick a prompt with fzf and print it"
  Write-Host "  -Query <text>   seed the fzf query"
  Write-Host "  -Copy           copy the selection to the clipboard instead of printing it"
  Write-Host "  -NoShell        hide shell-mode entries (started with '!')"
  Write-Host "  --help, -Help   show this help"
  Write-Host ""
  Write-Host "Multi-line prompts are printed whole. Ctrl+Alt+O in the prompt runs the"
  Write-Host "same picker and replaces the current input."
}

function och {
  <#
  .SYNOPSIS
    Fuzzy-search opencode prompt history with fzf.
  .PARAMETER Query
    Seed the fzf query.
  .PARAMETER Copy
    Copy the selected prompt to the clipboard instead of printing it.
  .PARAMETER NoShell
    Hide shell-mode entries (started with `!`).
  .PARAMETER Help
    Show usage.
  #>
  [CmdletBinding()]
  param(
    [string]$Query,
    [switch]$Copy,
    [switch]$NoShell,
    [switch]$Help
  )

  # -Help and -h bind to $Help; --help arrives as the positional $Query.
  if ($Help -or $Query -eq '--help' -or $Query -eq '-h') {
    Show-OchUsage
    return
  }

  $entries = Get-OpencodeHistory -ExcludeShell:$NoShell
  if ($entries.Count -eq 0) {
    Write-Error "No opencode prompt history found."
    return
  }

  $selected = Select-OpencodeHistoryEntry -Entries $entries -Query $Query
  if (-not $selected) { return }

  if ($Copy) {
    $selected | Set-Clipboard
    Write-Host "Copied to clipboard:"
  }
  $selected
}

# Bind Ctrl+Alt+O to fuzzy-search opencode prompts (like Ctrl+R for shell history)
# The lowercase 'o' matters: an uppercase letter in a chord means Shift.
Set-PSReadLineKeyHandler -Chord 'Ctrl+Alt+o' -ScriptBlock {
  Invoke-FzfOpencodeHistory
}
