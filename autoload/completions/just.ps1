## just
# https://just.systems

Register-ArgumentCompleter -CommandName 'just' -Native -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__justCompleterBusy) { return }
  $global:__justCompleterBusy = $true
  try {
    $generated = _Get-GeneratedScript -Name 'just-completions' -Command 'just' -Environment @{ JUST_COMPLETE = 'powershell' }
    if ($generated) { Invoke-Expression $generated }
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __justCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}