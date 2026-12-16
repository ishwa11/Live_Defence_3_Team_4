[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('APPROVED')]
  [string]$ApprovedExercise,
  [string]$OutputDirectory = 'exercise-output/v2.0.0'
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $root $OutputDirectory
if (-not $out.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw 'OutputDirectory must be inside this repository workspace.'
}
if (Test-Path $out) {
  throw "Output already exists: $out. Review it and remove it manually before rebuilding."
}

New-Item -ItemType Directory -Path $out -Force | Out-Null
Copy-Item (Join-Path $root 'index.html') $out
Copy-Item (Join-Path $root 'VERSION') $out
Copy-Item (Join-Path $root 'release-config.v2.0.0-exercise.example.json') (Join-Path $out 'release-config.json')
Copy-Item (Join-Path $root 'css') $out -Recurse
Copy-Item (Join-Path $root 'js') $out -Recurse
Copy-Item (Join-Path $root 'data') $out -Recurse
Set-Content -Path (Join-Path $out 'VERSION') -Value '2.0.0' -NoNewline

$artifact = Join-Path $root 'exercise-output/servicedesk-pro-2.0.0-isolated-exercise.zip'
Compress-Archive -Path (Join-Path $out '*') -DestinationPath $artifact -CompressionLevel Optimal
$checksum = (Get-FileHash -Path $artifact -Algorithm SHA256).Hash.ToLowerInvariant()
[ordered]@{
  application = 'ServiceDesk Pro'
  version = '2.0.0'
  artifactFilename = [System.IO.Path]::GetFileName($artifact)
  checksum = $checksum
  targetEnvironment = 'isolated-exercise-only'
  verificationResult = 'pending'
  generatedAtUtc = [DateTime]::UtcNow.ToString('o')
} | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $root 'exercise-output/release-manifest.json') -Encoding utf8

Write-Host "Built isolated exercise artifact: $artifact"
Write-Host "SHA-256: $checksum"
Write-Warning 'This artifact intentionally fails ticket priority calculation. Never upload or deploy it to a normal, shared, or production environment.'
