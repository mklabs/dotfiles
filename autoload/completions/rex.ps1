if (Get-Command rex -ErrorAction SilentlyContinue) {
  Invoke-Expression (_Get-GeneratedScript -Name 'rex-completions' -Command 'rex' -Arguments @('completion', 'powershell'))
}
