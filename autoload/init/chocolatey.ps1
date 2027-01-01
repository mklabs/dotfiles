## Chocolatey

# Import the Chocolatey Profile that contains the necessary code to enable
# tab-completions to function for `choco`.
# Be aware that if you are missing these lines from your profile, tab completion
# for `choco` will not function.
# See https://ch0.co/tab-completion for details.
#
# The module is loaded on first use so startup does not pay for its import.
$ChocolateyProfile = "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1"
if (Test-Path -LiteralPath $ChocolateyProfile) {
  function Update-SessionEnvironment {
    Import-Module $ChocolateyProfile
    Update-SessionEnvironment @args
  }
  Set-Alias -Name refreshenv -Value Update-SessionEnvironment

  Register-ArgumentCompleter -CommandName 'choco' -Native -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    if ($global:__chocoCompleterBusy) { return }
    $global:__chocoCompleterBusy = $true
    try {
      Import-Module $ChocolateyProfile
      $rootAst = $commandAst
      while ($rootAst.Parent) { $rootAst = $rootAst.Parent }
      return (TabExpansion2 -inputScript $rootAst.Extent.Text -cursorColumn $cursorPosition).CompletionMatches
    } finally {
      Remove-Variable -Name __chocoCompleterBusy -Scope Global -ErrorAction SilentlyContinue
    }
  }
}