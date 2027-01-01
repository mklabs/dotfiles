## rex
# https://www.superlogical.com/rex/docs

Register-ArgumentCompleter -CommandName 'rex' -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__rexCompleterBusy) { return }
  $global:__rexCompleterBusy = $true
  try {
    $generated = _Get-GeneratedScript -Name 'rex-completions' -Command 'rex' -Arguments @('completion', 'powershell')
    if ($generated) {
      $generated = $generated -replace '(?m)^(function|filter)\s+', '$1 global:'
      Invoke-Expression $generated
    }
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __rexCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}