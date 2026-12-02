#requires -Version 7.0
<#
.SYNOPSIS
    Measures line-level fidelity of every port-ledger row against FastMediaSorter and lists local-only source files.

.DESCRIPTION
    Read-only between-releases check (TOURST-0119, derived from TOURST-0116's measure-ledger.ps1):
    for every row in docs/port-ledger.jsonl, normalizes both FastMediaSorter source and Tourist
    destination (package rename com.sza.fastmediasorter -> com.sza.tourist, FastMediaSorter -> Tourist,
    trim lines, drop blanks/imports/packages/comments) and computes:
      - copied: share of destination lines present in the source (multiset overlap)
      - kept:   share of source lines present in the destination (multiset overlap)
    Also scans phone/src, wear/src and watchface/src for *.kt and *.xml files not covered by any ledger
    row (excluding /res/values*, which are watched per key in docs/port-values.jsonl).

    By default prints all rows (optionally filtered by -MaxKept), local-only files, and a summary without
    writing any file. Pass -OutDir to save ledger-similarity.json and local-only-files.json.

    Exit codes: 0 measured, 2 could not run (missing FastMediaSorter root, destination root, or malformed ledger).

.PARAMETER SourceRoot
    FastMediaSorter repository root (defaults to $env:TOURIST_FMS_ROOT or P:\ANDROID\FastMediaSorter_mob_v2).

.PARAMETER DestinationRoot
    Tourist repository root (defaults to this repository root).

.PARAMETER Ledger
    Path to port-ledger.jsonl (defaults to docs/port-ledger.jsonl).

.PARAMETER OutDir
    Optional directory to write ledger-similarity.json and local-only-files.json (read-only when omitted).

.PARAMETER Json
    Emit machine-readable JSON ({ summary, rows, localOnly }) to stdout.

.PARAMETER SummaryOnly
    Print only the aggregate summary and verdict line.

.PARAMETER MaxKept
    Only print ledger rows whose kept share is at or below this threshold (0.0..1.0, default 1.0).

.EXAMPLE
    pwsh -NoProfile -File tools/port-ledger/measure-fidelity.ps1

.EXAMPLE
    pwsh -NoProfile -File tools/port-ledger/measure-fidelity.ps1 -SummaryOnly

.EXAMPLE
    pwsh -NoProfile -File tools/port-ledger/measure-fidelity.ps1 -MaxKept 0.899 -Json
#>
[CmdletBinding()]
param(
    [string]$SourceRoot,
    [string]$DestinationRoot,
    [string]$Ledger,
    [string]$OutDir,
    [switch]$Json,
    [switch]$SummaryOnly,
    [ValidateRange(0.0, 1.0)][double]$MaxKept = 1.0
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot '_ledger.ps1')

function Get-NormalizedLines {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $raw = $raw -replace 'com\.sza\.fastmediasorter\.wear', 'com.sza.tourist.wear' -replace 'com\.sza\.fastmediasorter', 'com.sza.tourist'
    $raw = $raw -replace 'FastMediaSorter', 'Tourist'
    $list = [System.Collections.Generic.List[string]]::new()
    foreach ($part in ($raw -split "`r?`n")) {
        $trimmed = $part.Trim()
        if (-not $trimmed) { continue }
        if ($trimmed -match '^(import |package |//|\*|/\*\*|\*/)') { continue }
        $list.Add($trimmed)
    }
    return , $list
}

function Get-MultisetOverlap {
    param(
        [Parameter(Mandatory)][System.Collections.Generic.List[string]]$Numerator,
        [Parameter(Mandatory)][System.Collections.Generic.List[string]]$Denominator
    )
    if ($Numerator.Count -eq 0) { return 1.0 }
    $bag = [System.Collections.Generic.Dictionary[string, int]]::new([System.StringComparer]::Ordinal)
    foreach ($line in $Denominator) {
        $count = 0
        if ($bag.TryGetValue($line, [ref]$count)) { $bag[$line] = $count + 1 }
        else { $bag[$line] = 1 }
    }
    $hit = 0
    foreach ($line in $Numerator) {
        $count = 0
        if ($bag.TryGetValue($line, [ref]$count) -and $count -gt 0) {
            $bag[$line] = $count - 1
            $hit++
        }
    }
    return [math]::Round($hit / $Numerator.Count, 3)
}

function Write-Utf8Lf {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $normal = ($Text -replace "`r`n", "`n").TrimEnd("`n") + "`n"
    [System.IO.File]::WriteAllText($Path, $normal, [System.Text.UTF8Encoding]::new($false))
}

try {
    $srcRoot = Get-SourceRoot $SourceRoot
    $dstRoot = Get-DestinationRoot $DestinationRoot
    $ledgerPath = Get-LedgerFile $Ledger
    $rows = Get-LedgerRows $ledgerPath
} catch {
    Write-Host "measure-fidelity: COULD NOT VERIFY ($($_.Exception.Message))"
    exit 2
}

$results = [System.Collections.Generic.List[object]]::new($rows.Count)
$destSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($row in $rows) {
    $srcRel = [string]$row['source']
    $dstRel = [string]$row['destination']
    [void]$destSet.Add(($dstRel -replace '\\', '/'))
    $kind = Get-RowKind $row
    $srcFull = Join-Path $srcRoot ($srcRel -replace '/', '\')
    $dstFull = Join-Path $dstRoot ($dstRel -replace '/', '\')

    $srcLines = Get-NormalizedLines $srcFull
    $dstLines = Get-NormalizedLines $dstFull
    $hasBoth = ($null -ne $srcLines) -and ($null -ne $dstLines)

    $results.Add([pscustomobject]@{
        source      = $srcRel
        destination = $dstRel
        kind        = $kind
        srcLines    = if ($null -ne $srcLines) { $srcLines.Count } else { -1 }
        dstLines    = if ($null -ne $dstLines) { $dstLines.Count } else { -1 }
        copied      = if ($hasBoth) { Get-MultisetOverlap $dstLines $srcLines } else { -1.0 }
        kept        = if ($hasBoth) { Get-MultisetOverlap $srcLines $dstLines } else { -1.0 }
    })
}

$localOnly = [System.Collections.Generic.List[object]]::new()
$prefixLen = $dstRoot.TrimEnd('\', '/').Length + 1
foreach ($module in @('phone', 'wear', 'watchface')) {
    $srcDir = Join-Path $dstRoot "$module\src"
    if (-not (Test-Path -LiteralPath $srcDir -PathType Container)) { continue }
    foreach ($file in [System.IO.Directory]::EnumerateFiles($srcDir, '*', [System.IO.SearchOption]::AllDirectories)) {
        $ext = [System.IO.Path]::GetExtension($file)
        if ($ext -ne '.kt' -and $ext -ne '.xml') { continue }
        $rel = $file.Substring($prefixLen) -replace '\\', '/'
        if ($destSet.Contains($rel) -or $rel -match '/res/values') { continue }
        $lineCount = [System.IO.File]::ReadAllLines($file).Length
        $localOnly.Add([pscustomobject]@{ path = $rel; lines = $lineCount })
    }
}
$sortedLocalOnly = @($localOnly | Sort-Object -Property @{ Expression = 'lines'; Descending = $true }, @{ Expression = 'path'; Descending = $false })

$measured = @($results | Where-Object { $_.kept -ge 0 })
$missingSrc = @($results | Where-Object { $_.srcLines -lt 0 }).Count
$missingDst = @($results | Where-Object { $_.dstLines -lt 0 }).Count
$keptHigh = @($measured | Where-Object { $_.kept -ge 0.9 }).Count
$keptMid = @($measured | Where-Object { $_.kept -ge 0.5 -and $_.kept -lt 0.9 }).Count
$keptLow = @($measured | Where-Object { $_.kept -lt 0.5 }).Count
$meanKept = if ($measured.Count -gt 0) { [math]::Round((($measured | Measure-Object -Property kept -Average).Average), 3) } else { 0.0 }
$meanCopied = if ($measured.Count -gt 0) { [math]::Round((($measured | Measure-Object -Property copied -Average).Average), 3) } else { 0.0 }
$localTotalLines = if ($sortedLocalOnly.Count -gt 0) { [int](($sortedLocalOnly | Measure-Object -Property lines -Sum).Sum) } else { 0 }

$summary = [ordered]@{
    rows             = $results.Count
    measured         = $measured.Count
    missingSource    = $missingSrc
    missingDest      = $missingDst
    keptGe09         = $keptHigh
    kept05To09       = $keptMid
    keptLt05         = $keptLow
    meanKept         = $meanKept
    meanCopied       = $meanCopied
    localOnlyFiles   = $sortedLocalOnly.Count
    localOnlyLines   = $localTotalLines
}

if ($OutDir) {
    Write-Utf8Lf (Join-Path $OutDir 'ledger-similarity.json') ($results.ToArray() | ConvertTo-Json -Depth 4)
    Write-Utf8Lf (Join-Path $OutDir 'local-only-files.json') ($sortedLocalOnly | ConvertTo-Json -Depth 3)
}

if ($Json) {
    $filteredRows = @($results | Where-Object { $_.kept -lt 0 -or $_.kept -le $MaxKept })
    [ordered]@{
        summary   = $summary
        rows      = $filteredRows
        localOnly = $sortedLocalOnly
    } | ConvertTo-Json -Depth 5
    exit 0
}

if (-not $SummaryOnly) {
    Write-Host '=== Ledger rows ==='
    foreach ($item in $results) {
        if ($item.kept -ge 0 -and $item.kept -gt $MaxKept) { continue }
        if ($item.srcLines -lt 0 -or $item.dstLines -lt 0) {
            $tag = if ($item.srcLines -lt 0 -and $item.dstLines -lt 0) { 'MISSING-BOTH' } elseif ($item.srcLines -lt 0) { 'MISSING-SRC' } else { 'MISSING-DST' }
            Write-Host ("{0,-12} [{1}] {2} <- {3}" -f $tag, $item.kind, $item.destination, $item.source)
        } else {
            Write-Host ("kept={0:F3} copied={1:F3} [{2}] {3} <- {4}" -f $item.kept, $item.copied, $item.kind, $item.destination, $item.source)
        }
    }
    Write-Host '=== Local-only files (excluding /res/values*) ==='
    foreach ($loc in $sortedLocalOnly) {
        Write-Host ("{0,5} {1}" -f $loc.lines, $loc.path)
    }
}

Write-Host '=== Summary ==='
Write-Host "rows: $($summary.rows) (measured: $($summary.measured), missing source: $missingSrc, missing destination: $missingDst)"
Write-Host "kept>=0.9: $keptHigh; 0.5-0.9: $keptMid; <0.5: $keptLow; mean kept: $meanKept; mean copied: $meanCopied"
Write-Host "local-only files: $($summary.localOnlyFiles), lines: $($summary.localOnlyLines)"
Write-Host "OK: fidelity measured ($($summary.rows) ledger row(s), $($summary.localOnlyFiles) local-only file(s))"
exit 0
