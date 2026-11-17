#requires -Version 7.0
<#
.SYNOPSIS
    Gate of the promotion sources (S0012 P3, P3a and acceptance 9, 10, 12, 14; canon PROMOTION.md sections 1, 2 and 4): no forbidden
    term in a published source or a discoverability field, the Play listings inside their limits and in agreement with
    docs/POSITIONING.md, honest topics, one contact, no analytics or advertising SDK in a build file.
.DESCRIPTION
    Reads tools/promotion/forbidden-terms.json and the sources named in tools/promotion/_promotion.ps1 (the README, the positioning
    source, the copy deck, the help prose, the pages of site/, every string table of phone, wear and watchface, the six
    docs/play/PLAY_LISTING*.md files and the build files and manifests). Writes nothing, reads no network. Findings, one per line,
    kind first (BAD-LIST, MISSING, FORBIDDEN-TERM, FORBIDDEN-FIELD, FORBIDDEN-BUILD, LIMIT, TOPICS, CONTACT, AGREE, POINTER - the
    kinds are described in _promotion.ps1), then the verdict line.
.PARAMETER RepoRoot
    Repository root. Default: two levels above this script's folder.
.NOTES
    Exit codes (CHECK-VERDICT): 0 passed; 1 at least one finding; 2 could not verify (the root or a source cannot be read).
    The last line on stdout is the verdict line.
#>
[CmdletBinding()]
param([string]$RepoRoot = '')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $RepoRoot) { $RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
. (Join-Path $PSScriptRoot '_promotion.ps1')
if (-not (Test-Path -LiteralPath $RepoRoot -PathType Container)) { Write-Host "assert-promotion: COULD NOT VERIFY (no folder $RepoRoot)"; exit 2 }
try { $result = Invoke-PromotionGate -Root $RepoRoot } catch { Write-Host "assert-promotion: COULD NOT VERIFY ($($_.Exception.Message))"; exit 2 }
foreach ($f in $result.Findings) { Write-Host $f }
$c = $result.Counts
$detail = "$($c.Published) published sources, $($c.Listings) listings, $($c.Fields) field groups, $($c.Build) build files, $($c.Terms) terms"
if ($result.Findings.Count -eq 0) { Write-Host "assert-promotion: PASS ($detail)"; exit 0 }
Write-Host "assert-promotion: FAIL ($($result.Findings.Count) findings; $detail)"
exit 1
