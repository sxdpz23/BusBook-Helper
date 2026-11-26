$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $projectRoot
$relay = $null
try {
  $ready = $false
  try {
    $check = Invoke-WebRequest 'http://127.0.0.1:8765/api/msrtc/health' -NoProxy -TimeoutSec 1 -ErrorAction Stop
    $ready = $check.Content -eq 'BusBook MSRTC relay'
  } catch { }
  if (-not $ready) {
    $relay = Start-Job -ScriptBlock {
      param($root)
      Set-Location $root
      & dart run tool/serve_web.dart 8765
    } -ArgumentList $projectRoot
    for ($attempt = 0; $attempt -lt 60; $attempt++) {
      if ($relay.State -ne 'Running') {
        Receive-Job $relay
        throw 'The MSRTC relay could not start. Check whether port 8765 is already in use.'
      }
      try {
        $check = Invoke-WebRequest 'http://127.0.0.1:8765/api/msrtc/health' -NoProxy -TimeoutSec 1 -ErrorAction Stop
        if ($check.Content -eq 'BusBook MSRTC relay') { $ready = $true; break }
      } catch { }
      Start-Sleep -Milliseconds 500
    }
  }
  if (-not $ready) { throw 'The MSRTC relay did not start on port 8765.' }
  Write-Host 'MSRTC relay is ready. Starting Flutter in Chrome...'
  & flutter run -d chrome @args
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  if ($null -ne $relay) {
    Stop-Job $relay -ErrorAction SilentlyContinue
    Remove-Job $relay -Force -ErrorAction SilentlyContinue
  }
}
