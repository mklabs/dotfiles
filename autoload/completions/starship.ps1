## Starship
# https://starship.rs

Register-ArgumentCompleter -CommandName 'starship' -Native -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__starshipCompleterBusy) { return }
  $global:__starshipCompleterBusy = $true
  try {
    $generated = _Get-GeneratedScript -Name 'starship-completions' -Command 'starship' -Arguments @('completions', 'power-shell')
    if ($generated) { Invoke-Expression $generated }
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __starshipCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}