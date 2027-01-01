## deno
# https://deno.land

Register-ArgumentCompleter -CommandName 'deno' -Native -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__denoCompleterBusy) { return }
  $global:__denoCompleterBusy = $true
  try {
    . (Join-Path $PSScriptRoot 'deno\deno.completions.ps1')
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __denoCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}