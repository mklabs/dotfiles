## Docker
# https://github.com/matt9ucci/DockerCompletion

Register-ArgumentCompleter -CommandName 'docker' -Native -ScriptBlock {
  param($wordToComplete, $commandAst, $cursorPosition)

  if ($global:__dockerCompleterBusy) { return }
  $global:__dockerCompleterBusy = $true
  try {
    Import-Module DockerCompletion
    $rootAst = $commandAst
    while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
    return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
  } finally {
    Remove-Variable -Name __dockerCompleterBusy -Scope Global -ErrorAction SilentlyContinue
  }
}