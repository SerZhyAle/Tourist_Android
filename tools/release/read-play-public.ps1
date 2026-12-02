#requires -Version 7.0
<#
.SYNOPSIS
    GOOGLE-PLAY 0.1 section 4 rung 3, the public half: what play.google.com serves for each console app of Tourist.

.DESCRIPTION
    Rule 20: what the console holds is not what Play serves, so a publication is proven by the public store page.
    For each application id and each listing language (en, ru, uk by default) this reads
    https://play.google.com/store/apps/details?id=<id>&hl=<lang> and prints one line: the HTTP status, the page title,
    the "Updated on" date when the page shows one, and whether -ExpectText (for example the first words of the short
    description) appears. Writes nothing; one anonymous GET per line, no cookie, no account.

    The track half of rung 3 (rules 12, 15) and the commit mode (rule 18) are read back by publish-play-release.ps1 -Mode ReadBack (a configured track and a lifecycle GET, never public serving); the owner reads
    the console's release pages and records them in docs/play/PLAY_RELEASE_RECORD.md.

.EXAMPLE
    pwsh -NoProfile -File tools/release/read-play-public.ps1
    pwsh -NoProfile -File tools/release/read-play-public.ps1 -AppId com.sza.tourist -ExpectText 'Tourist'

.NOTES
    Exit codes: 0 every page answers 200 (and carries -ExpectText when given), 1 a page does not, 2 the read could not run.
    A network read: release tier, not part of the fast checks.
#>
[CmdletBinding()]
param(
    [string[]] $AppId = @('com.sza.tourist', 'com.sza.tourist.watchface'),
    [string[]] $Language = @('en', 'ru', 'uk'),
    [string] $ExpectText,
    [int] $TimeoutSec = 30
)

$ErrorActionPreference = 'Stop'
$bad = 0
try {
    foreach ($id in $AppId) {
        foreach ($lang in $Language) {
            $url = "https://play.google.com/store/apps/details?id=$([uri]::EscapeDataString($id))&hl=$lang"
            $response = Invoke-WebRequest -Uri $url -TimeoutSec $TimeoutSec -SkipHttpErrorCheck -MaximumRedirection 5
            $status = [int]$response.StatusCode
            $body = [string]$response.Content
            $title = if ($body -match '<title[^>]*>([^<]*)</title>') { [Net.WebUtility]::HtmlDecode($Matches[1]).Trim() } else { '-' }
            $updated = if ($body -match '(?s)Updated on</div>\s*<div[^>]*>([^<]+)<') { $Matches[1].Trim() } else { '-' }
            $expect = if ($ExpectText) { if ($body.Contains($ExpectText)) { 'expected text found' } else { 'expected text MISSING' } } else { '' }
            if ($status -ne 200 -or ($ExpectText -and -not $body.Contains($ExpectText))) { $bad++ }
            Write-Output ("  {0} {1,-28} {2,-3} title: {3}; updated: {4}{5}" -f $status, $id, $lang, $title, $updated, $(if ($expect) { "; $expect" }))
        }
    }
    $total = $AppId.Count * $Language.Count
    if ($bad) { Write-Output "PLAY-PUBLIC: $bad of $total page(s) not served as expected"; exit 1 }
    Write-Output "PLAY-PUBLIC: $total page(s) answer 200"
    exit 0
} catch {
    Write-Error "read-play-public could not run: $($_.Exception.Message)" -ErrorAction Continue
    exit 2
}
