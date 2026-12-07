
# opencode.ps1 — AI-powered commit message helpers
#
# Thin wrappers around the `opencode` CLI: ask an agent to write a commit
# message for the current git changes.
#
# Functions:
#
# cm [-Copy]  — Commit message on stdout only (subject + optional body), for
#               staged changes (unstaged if nothing is staged). Pipe it with
#               `cm | Set-Clipboard` (unicode-safe) or `cm > msg.txt`. `-Copy`
#               copies via Set-Clipboard as well. `cm | clip` works for ASCII.
#
# cmr [-Copy] — Same as cm, but the agent reviews the changes first.
#
# cmtui       — Prefill the interactive TUI with a commit-message prompt
#               (`opencode --prompt`); nothing is committed for you.
#
# cmtuir      — Same as cmtui, but prefixed with /review.
#
# Model       — cm/cmr run headless on opencode/deepseek-v4.1-flash-free;
#               set $env:OC_COMMIT_MODEL to override. cmtui/cmtuir use the
#               configured default model.
#
# oc-help     — Print lines 1–28 of this file via bat.
#
# `opencode run --format json` streams events as JSON lines, so only the final
# assistant message reaches stdout.

function oc-commit-message {
  param([switch]$Review)

  $model = if ($env:OC_COMMIT_MODEL) { $env:OC_COMMIT_MODEL } else { 'opencode/deepseek-v4.1-flash-free' }

  $prompt = if ($Review) {
    "/review Review the staged changes, then write a git commit message. Output only the commit message: one concise subject line, then an optional short body describing the most important changes."
  } else {
    "Write a git commit message for the staged changes in this repository. Inspect git diff --staged with your tools; if nothing is staged, inspect git diff. Output only the commit message: one concise subject line, then an optional short body describing the most important changes."
  }

  $prompt += " Use conventional-commit style when it fits. Do not hard-wrap lines. Never use em dashes. No code fences, no quotes, no preamble, no explanation."

  Write-Host "Running: opencode run --format json --agent plan --model $model" -ForegroundColor DarkGray
  $lines = opencode run --format json --agent plan --archived --model $model "$prompt"
  if ($LASTEXITCODE -ne 0) {
    Write-Error "opencode failed (exit $LASTEXITCODE)"
    return
  }

  $events = foreach ($line in $lines) {
    try { $line | ConvertFrom-Json } catch { }
  }

  $lastId = ($events | Where-Object { $_.type -eq 'step_finish' } | Select-Object -Last 1).part.messageID
  $texts = if ($lastId) {
    $events | Where-Object { $_.type -eq 'text' -and $_.part.messageID -eq $lastId }
  } else {
    $events | Where-Object { $_.type -eq 'text' } | Select-Object -Last 1
  }

  if (-not $texts) {
    Write-Error 'No commit message returned.'
    return
  }

  $message = (($texts | ForEach-Object { $_.part.text }) -join "`n").Trim()
  $message = $message -replace '^```[^\r\n]*\r?\n', '' -replace '\r?\n```\s*$', ''
  $message.Trim()
}

function cm {
  param([switch]$Copy)

  $message = oc-commit-message
  if ($Copy -and $message) {
    Set-Clipboard -Value $message
    Write-Host 'Copied commit message to clipboard'
  }
  $message
}

function cmr {
  param([switch]$Copy)

  $message = oc-commit-message -Review
  if ($Copy -and $message) {
    Set-Clipboard -Value $message
    Write-Host 'Copied commit message to clipboard'
  }
  $message
}

function cmtui {
  $prompt = "Suggest a commit message for the git staged changes (or unstaged if no staged changes). Concise commit message with small commit body describing the most important changes. No line break folding in bullet lists or body description."

  Write-Host 'Running: opencode --prompt "$prompt"' -ForegroundColor DarkGray
  opencode --prompt "$prompt"
}

function cmtuir {
  $prompt = "/review Review and suggest a commit message for the git staged changes. Concise commit message with small commit body describing the most important changes. No line break folding in bullet lists or body description."

  Write-Host 'Running: opencode --prompt "$prompt"' -ForegroundColor DarkGray
  opencode --prompt "$prompt"
}

function oc-help {
  bat "$PSScriptRoot\opencode.ps1" -r :28
}
