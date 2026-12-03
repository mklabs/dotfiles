# nvim
# Launch nvim with a different NVIM_APPNAME without leaking it into the session.
function nvapp {
  param(
    [Parameter(Mandatory)][string]$Name,
    [Parameter(ValueFromRemainingArguments)][string[]]$Rest
  )

  $previous = $env:NVIM_APPNAME
  try {
    $env:NVIM_APPNAME = $Name
    nvim @Rest
  }
  finally {
    if ([string]::IsNullOrEmpty($previous)) {
      Remove-Item Env:\NVIM_APPNAME -ErrorAction SilentlyContinue
    }
    else {
      $env:NVIM_APPNAME = $previous
    }
  }
}

function nvc { nvapp 'nvim.custom' @args }
function nvk { nvapp 'nvim.kickstart' @args }
function nvl { nvapp 'nvim.lazy' @args }
function nva { nvapp 'nvim.advent' @args }
function nvmk { nvapp 'nvim.mklabs-advent' @args }
function nvr { nvapp 'nvim.rust' @args }
