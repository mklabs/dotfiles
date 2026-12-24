$script:RexWindowsClient = $env:COMPUTERNAME
$script:RexShells = @('pwsh.exe', 'powershell.exe', 'cmd.exe', 'bash.exe', 'sh.exe', 'wsl.exe')

function Get-RexQuickTerminalSession {
  $sessions = (rex ls --json 2>$null | ConvertFrom-Json).sessions
  $sessions | Where-Object { $_.label -eq 'quick-terminal' } | Select-Object -First 1
}

function Get-RexFocusedBlockId {
  param (
    [Parameter(Mandatory)]
    [string]$SessionId
  )

  $view = rex session inspect $SessionId --json 2>$null | ConvertFrom-Json
  $window = $view.windows | Where-Object { $_.window_id -eq $view.active_window_id } | Select-Object -First 1
  if (-Not ($window)) {
    $window = $view.windows | Select-Object -First 1
  }
  if ($window) {
    $window.focused_block_id
  }
}

function Get-RexBlockProcess {
  param (
    [Parameter(Mandatory)]
    [string]$SessionId,
    [Parameter(Mandatory)]
    [string]$BlockId
  )

  rex block call -s $SessionId -b $BlockId process 2>$null | ConvertFrom-Json
}

function Wait-RexShell {
  param (
    [Parameter(Mandatory)]
    [string]$SessionId,
    [Parameter(Mandatory)]
    [string]$BlockId,
    [string[]]$StopFor = @(),
    [int]$TimeoutSeconds = 8
  )

  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  $info = $null

  do {
    $info = Get-RexBlockProcess $SessionId $BlockId
    $name = $info.foreground.name
    if ($name -and ($StopFor -contains $name)) {
      return $info
    }
    if ($name -and ($script:RexShells -contains $name)) {
      $screen = rex capture -s $SessionId -b $BlockId --trim --unwrap 2>$null | Out-String
      if ($screen -match '\d{1,2}:\d{2}') {
        return $info
      }
    }
    if ((Get-Date) -lt $deadline) {
      Start-Sleep -Milliseconds 150
    }
  } while ((Get-Date) -lt $deadline)

  return $info
}

function Invoke-RexQuickTerminalCommand {
  param (
    [Parameter(Mandatory)]
    [string]$Command,
    [string[]]$SkipIfRunning = @()
  )

  $current = rex whoami --json 2>$null | ConvertFrom-Json
  $quick = Get-RexQuickTerminalSession

  if (-Not ($quick)) {
    rex -C $script:RexWindowsClient do client.quick_terminal.toggle | Out-Null
    for ($i = 0; $i -lt 30 -and -Not ($quick); $i++) {
      Start-Sleep -Milliseconds 100
      $quick = Get-RexQuickTerminalSession
    }
  }

  if (-Not ($quick)) {
    Write-Error "Rex Quick Terminal session did not start."
    return
  }

  if ($current.session_id -ne $quick.session_id) {
    rex -C $script:RexWindowsClient do client.quick_terminal.toggle | Out-Null
    Start-Sleep -Milliseconds 150
  }

  $blockId = Get-RexFocusedBlockId $quick.session_id
  if (-Not ($blockId)) {
    Write-Error "Could not find the Quick Terminal shell."
    return
  }

  $processInfo = Wait-RexShell -SessionId $quick.session_id -BlockId $blockId -StopFor $SkipIfRunning
  $foreground = $processInfo.foreground.name
  if ($SkipIfRunning -contains $foreground) {
    return
  }

  if ($foreground -and ($script:RexShells -notcontains $foreground)) {
    rex send-key -s $quick.session_id -b $blockId ctrl+c | Out-Null
    Start-Sleep -Milliseconds 200
  }

  rex send --submit -s $quick.session_id -b $blockId $Command | Out-Null
}

function floatingterm {
  param (
    [string]$Command = ""
  )

  $before = @((rex ls --json 2>$null | ConvertFrom-Json).sessions | ForEach-Object { $_.session_id })
  rex -C $script:RexWindowsClient do client.window.new | Out-Null

  $newSession = $null
  for ($i = 0; $i -lt 40 -and -Not ($newSession); $i++) {
    Start-Sleep -Milliseconds 100
    $sessions = (rex ls --json 2>$null | ConvertFrom-Json).sessions
    $newSession = $sessions | Where-Object { $before -notcontains $_.session_id } | Select-Object -First 1
  }

  if (-Not ($newSession)) {
    Write-Error "New Rex window did not open."
    return
  }

  if (-Not ($Command)) {
    return
  }

  $blockId = $null
  for ($i = 0; $i -lt 40 -and -Not ($blockId); $i++) {
    $blockId = Get-RexFocusedBlockId $newSession.session_id
    if (-Not ($blockId)) {
      Start-Sleep -Milliseconds 100
    }
  }

  if (-Not ($blockId)) {
    Write-Error "Could not find the shell in the new Rex window."
    return
  }

  Wait-RexShell -SessionId $newSession.session_id -BlockId $blockId | Out-Null
  rex send --submit -s $newSession.session_id -b $blockId $Command | Out-Null
}

function quake {
  param (
    [string]$Command = ""
  )

  if ($Command) {
    Invoke-RexQuickTerminalCommand -Command $Command
    return
  }

  rex -C $script:RexWindowsClient do client.quick_terminal.toggle
}

function qtop {
  Invoke-RexQuickTerminalCommand -Command 'btop' -SkipIfRunning @('btop4win.exe', 'btop.exe')
}

function ftop {
  Invoke-RexQuickTerminalCommand -Command 'btop' -SkipIfRunning @('btop4win.exe', 'btop.exe')
}
