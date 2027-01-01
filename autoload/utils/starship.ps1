# starship.ps1 - Starship flavor switcher
#
# starship-flavor [<name>] [-i|--interactive] [-s|--save]
#
# With no name, list flavors under starship/ and mark the active one and the
# saved default. With a name, point STARSHIP_CONFIG at starship/<name>.toml for
# the current shell. -i/--interactive picks with fzf; -s/--save writes the
# chosen flavor to starship/default for future shells.

function starship-flavor {
  $dir = (Resolve-Path (Join-Path $PSScriptRoot '..\..\starship')).Path
  $flavors = @(Get-ChildItem -Path $dir -Filter '*.toml' | Sort-Object BaseName | ForEach-Object { $_.BaseName })
  $defaultFile = Join-Path $dir 'default'
  $savedDefault = if (Test-Path -LiteralPath $defaultFile) { (Get-Content -LiteralPath $defaultFile -Raw).Trim() } else { '' }

  $name = ''
  $interactive = $false
  $save = $false
  $showHelp = $false

  foreach ($arg in $args) {
    if ($arg -in @('-h', '--help')) {
      $showHelp = $true
    } elseif ($arg -in @('-i', '--interactive')) {
      $interactive = $true
    } elseif ($arg -in @('-s', '--save')) {
      $save = $true
    } elseif ($arg.StartsWith('-')) {
      Write-Error "Unknown option: $arg"
      return
    } elseif ($name) {
      Write-Error "Unexpected argument: $arg"
      return
    } else {
      $name = $arg
    }
  }

  if ($showHelp) {
    Write-Host 'usage: starship-flavor [<name>] [-i|--interactive] [-s|--save]'
    Write-Host "flavors: $($flavors -join ', ')"
    return
  }

  if ($interactive) {
    if ($name) {
      Write-Error 'Use either a flavor name or -i/--interactive'
      return
    }
    $fzf = Get-Command fzf -ErrorAction SilentlyContinue
    if (-not $fzf) {
      Write-Error 'fzf not found on PATH'
      return
    }
    $choice = $flavors | & $fzf.Source --height 40% --reverse
    if (-not $choice) {
      return
    }
    $name = ($choice | Select-Object -First 1).ToString().Trim()
  }

  if (-not $name) {
    if ($save) {
      Write-Error 'Missing flavor name for --save'
      return
    }
    $current = if ($env:STARSHIP_CONFIG) { [IO.Path]::GetFileNameWithoutExtension($env:STARSHIP_CONFIG) } else { '' }
    foreach ($flavor in $flavors) {
      $mark = if ($flavor -eq $current) { '*' } else { ' ' }
      $suffix = if ($flavor -eq $savedDefault) { ' (default)' } else { '' }
      Write-Host "$mark $flavor$suffix"
    }
    return
  }

  if ($flavors -notcontains $name) {
    Write-Error "Unknown starship flavor: $name (choose: $($flavors -join ', '))"
    return
  }

  $env:STARSHIP_CONFIG = Join-Path $dir "$name.toml"

  if ($save) {
    [IO.File]::WriteAllText($defaultFile, "$name`n")
    Write-Host "starship flavor: $name (saved default)"
  } else {
    Write-Host "starship flavor: $name"
  }
}
