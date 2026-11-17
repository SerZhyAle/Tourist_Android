#requires -Version 7.0
<# Seed only same-day matching ledger snapshots; other history is informational. #>
[CmdletBinding(PositionalBinding = $false)]
param([string] $Ledger, [string] $History)

. (Join-Path $PSScriptRoot '_ledger.ps1')
$ErrorActionPreference = 'Stop'
trap { Write-Host "baseline-from-history: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }

$ledgerPath = Get-LedgerFile $Ledger
if (-not $History) { $History = Join-Path $script:RepoRoot 'docs/port-history-baseline.jsonl' }
if (-not (Test-Path -LiteralPath $History -PathType Leaf)) { throw "History file '$History' is missing." }
$rows = Get-LedgerRows $ledgerPath
$snapshots = @{}
foreach ($line in [System.IO.File]::ReadAllLines($History)) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $snapshot = $line | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    if ($snapshots.ContainsKey($snapshot['destination'])) { throw "Duplicate historical destination '$($snapshot['destination'])'." }
    $snapshots[$snapshot['destination']] = $snapshot
}
$seeded = 0
foreach ($row in $rows) {
    if ($row.ContainsKey('destinationSha256') -or -not $snapshots.ContainsKey($row['destination'])) { continue }
    $snap = $snapshots[$row['destination']]
    $anchor = if ($row.ContainsKey('carriedOn')) { $row['carriedOn'] } else { $row['portedOn'] }
    if ($snap['sameDayLedgerMatch'] -eq $true -and $snap['source'] -eq $row['source'] -and
        $snap['sourceSha256'] -eq $row['sourceSha256'] -and $snap['anchorOn'] -eq $anchor -and
        $snap['snapshotOn'] -eq $anchor -and $snap['destinationSha256'] -match '^[0-9a-f]{64}$') {
        $row['destinationSha256'] = $snap['destinationSha256']
        $seeded++
    }
}
if ($seeded) { Save-LedgerRows $ledgerPath $rows }
Write-Host "baseline-from-history: seeded $seeded same-day snapshot(s); other port-time hashes remain unknown."
exit 0
