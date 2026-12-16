[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('APPROVED')]
  [string]$ApprovedExercise
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$plans = @(
  @{ Version = '2.0.0'; Directory = 'v2.0.0'; Config = 'release-config.v2.0.0-exercise.example.json' },
  @{ Version = '2.0.1'; Directory = 'v2.0.1'; Config = 'release-config.json' }
)
$files = @('index.html', 'VERSION')
$folders = @('css', 'js', 'data')

foreach ($plan in $plans) {
  $appPath = Join-Path (Join-Path (Join-Path $root 'members') $plan.Directory) 'app'
  if (Test-Path $appPath) {
    throw "Snapshot already exists: $appPath. Review and remove it manually before rebuilding."
  }
  New-Item -ItemType Directory -Path $appPath -Force | Out-Null
  foreach ($file in $files) { Copy-Item (Join-Path $root $file) $appPath }
  foreach ($folder in $folders) { Copy-Item (Join-Path $root $folder) $appPath -Recurse }
  Copy-Item (Join-Path $root $plan.Config) (Join-Path $appPath 'release-config.json')
  Set-Content -Path (Join-Path $appPath 'VERSION') -Value $plan.Version -NoNewline
  Write-Host "Created source snapshot: $appPath (v$($plan.Version))"
}

Write-Warning 'v2.0.0 snapshot intentionally fails valid ticket priority calculation. Keep it isolated; this script does not deploy or upload either snapshot.'
