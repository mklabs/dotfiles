# lazygit.ps1 — lazygit integration helpers
#
# lazygit-cm — Generate a commit message with `cm`, then open git's editor
#              pre-filled. Backs lazygit's <c-g> custom command (see
#              docs/lazygit.md). Requires staged changes: git commit only
#              commits the index. The editor comes from core.editor / $EDITOR.

function lazygit-cm {
  if (-not (Get-Command cm -CommandType Function -ErrorAction Ignore)) {
    . "$PSScriptRoot\opencode.ps1"
  }

  # exits 0 when nothing is staged
  git diff --cached --quiet
  if ($LASTEXITCODE -eq 0) {
    Write-Host 'No staged changes. Stage files in lazygit first.' -ForegroundColor Yellow
    return
  }

  $message = cm
  if (-not $message) {
    Write-Host 'cm returned no message.' -ForegroundColor Yellow
    return
  }

  $file = Join-Path ([System.IO.Path]::GetTempPath()) "lazygit-cm-$([guid]::NewGuid().ToString('N')).txt"
  try {
    [System.IO.File]::WriteAllText($file, $message, [System.Text.UTF8Encoding]::new($false))
    git commit --edit --file $file
  } finally {
    Remove-Item -LiteralPath $file -ErrorAction Ignore
  }
}
