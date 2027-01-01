## github cli
# https://cli.github.com/
# https://github.com/cli/cli

Register-ArgumentCompleter -CommandName 'gh' -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__ghCompleterBusy) { return }
  $global:__ghCompleterBusy = $true
  try {
    $generated = _Get-GeneratedScript -Name 'gh-completions' -Command 'gh' -Arguments @('completion', '-s', 'powershell')
    if ($generated) {
      $generated = $generated -replace '(?m)^(function|filter)\s+', '$1 global:'
      Invoke-Expression $generated
    }
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __ghCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}