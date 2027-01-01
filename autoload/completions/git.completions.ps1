## Git
# https://github.com/dahlbyk/posh-git

Register-ArgumentCompleter -CommandName 'git', 'tgit', 'gitk' -Native -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__gitCompleterBusy) { return }
  $global:__gitCompleterBusy = $true
  try {
    Import-Module posh-git
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __gitCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}