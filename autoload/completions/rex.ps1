if (Get-Command rex -ErrorAction SilentlyContinue) {
  rex completion powershell | Out-String | Invoke-Expression
}
