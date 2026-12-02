#requires -Version 7.0
<#
.SYNOPSIS
    Writes one dated metrics checkpoint of the free-promotion campaign (S0012 P11, acceptance 8, canon PROMOTION.md section 7):
    every counter a stranger or the owner's own token can read, read now, as a file under
    PLAN/TOURST-0012_free-promotion-campaign/metrics/.
.DESCRIPTION
    Read-only toward every service: GitHub API reads through gh (repository, releases and asset download counts without checksum
    files, the traffic views and clones, the social-preview flag), HTTP HEAD reads of the published pages and of the Play listing
    address, and the local sitemap. It posts nothing and sends no identifier. A counter that cannot exist is written
    "not applicable", a read that failed "unreadable (reason)", an owner-held counter (Play Console installs, Search Console, Bing)
    "unknown (owner-held)". Nothing is estimated and no number is typed by hand. The live GitHub description and topics are compared
    with docs/POSITIONING.md (acceptance 12, the half the offline gate cannot read).
    The GitHub traffic API forgets after fourteen days, so run it at most fourteen days apart while outreach is active.
.PARAMETER Baseline
    Writes <date>-baseline.md instead of <date>-checkpoint.md.
.PARAMETER Owner
    GitHub owner (default SerZhyAle).
.PARAMETER Repo
    GitHub repository (default Tourist_Android).
.PARAMETER OutDir
    Output folder (default PLAN/TOURST-0012_free-promotion-campaign/metrics).
.NOTES
    Exit codes: 0 the file was written (unreadable counters are recorded in it, not failed); 2 the file could not be written.
    Last line: write-checkpoint: wrote <path> (<n> unreadable).
#>
[CmdletBinding()]
param(
    [switch]$Baseline,
    [string]$Owner = 'SerZhyAle',
    [string]$Repo = 'Tourist_Android',
    [string]$OutDir = ''
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $PSScriptRoot '_promotion.ps1')
if (-not $OutDir) { $OutDir = Join-Path $root 'PLAN/TOURST-0012_free-promotion-campaign/metrics' }
$unreadable = 0

function Invoke-Gh([string[]]$GhArgs) {
    try { $out = & gh @GhArgs 2>&1; $code = $LASTEXITCODE } catch { return @{ Ok = $false; Text = $_.Exception.Message } }
    return @{ Ok = ($code -eq 0); Text = (($out | ForEach-Object { "$_" }) -join "`n").Trim() }
}
function Format-Unreadable([string]$Why) {
    $script:unreadable++
    $short = ($Why -split "`n")[0]; if ($short.Length -gt 100) { $short = $short.Substring(0, 100) }
    return "unreadable ($short)"
}
function Get-HttpStatus([string]$Url) {
    try { $r = Invoke-WebRequest -Uri $Url -Method Head -MaximumRedirection 0 -SkipHttpErrorCheck -TimeoutSec 20; return "HTTP $([int]$r.StatusCode)" }
    catch { return Format-Unreadable $_.Exception.Message }
}

$rows = [Collections.Generic.List[string]]::new()
function Add-Row([string]$Counter, [string]$Value, [string]$How) { $script:rows.Add("| $Counter | $Value | $How |") }

# --- repository
$slug = "$Owner/$Repo"
$repoRead = Invoke-Gh @('api', "repos/$slug", '--jq', '{description,homepage,topics,stargazers_count,forks_count,visibility,has_pages}')
$live = $null
if ($repoRead.Ok) { try { $live = $repoRead.Text | ConvertFrom-Json } catch { $live = $null } }
if ($null -ne $live) {
    Add-Row 'Repository visibility' $live.visibility "gh api repos/$slug"
    Add-Row 'Stars' $live.stargazers_count "gh api repos/$slug"
    Add-Row 'Forks' $live.forks_count "gh api repos/$slug"
    Add-Row 'Description' "``$($live.description)``" "gh api repos/$slug"
    Add-Row 'Homepage' "``$($live.homepage)``" "gh api repos/$slug"
    Add-Row 'Topics' ("``" + (@($live.topics) -join ', ') + "``") "gh api repos/$slug ($(@($live.topics).Count) topics)"
} else {
    foreach ($c in 'Repository visibility', 'Stars', 'Forks', 'Description', 'Homepage', 'Topics') { Add-Row $c (Format-Unreadable $repoRead.Text) "gh api repos/$slug" }
}
$og = Invoke-Gh @('api', 'graphql', '-f', "query={repository(owner:`"$Owner`",name:`"$Repo`"){usesCustomOpenGraphImage}}", '--jq', '.data.repository.usesCustomOpenGraphImage')
Add-Row 'usesCustomOpenGraphImage' $(if ($og.Ok) { $og.Text } else { Format-Unreadable $og.Text }) 'gh api graphql'

# --- releases and assets
$rel = Invoke-Gh @('api', "repos/$slug/releases", '--jq', '[.[] | {tag: .tag_name, assets: [.assets[] | {name, download_count}]}]')
if ($rel.Ok) {
    $list = @($rel.Text | ConvertFrom-Json)
    if ($list.Count -eq 0) { Add-Row 'Releases' 'none' "gh api repos/$slug/releases"; Add-Row 'Release asset download_count' 'not applicable (no release)' 'checksum files excluded' }
    else {
        Add-Row 'Releases' "$($list.Count)" "gh api repos/$slug/releases"
        foreach ($r in $list) {
            $files = @($r.assets | Where-Object { $_.name -notmatch '(?i)(sha-?256|checksums?)' })
            $sum = ($files | Measure-Object -Property download_count -Sum).Sum
            Add-Row "Downloads of $($r.tag)" "$([int]$sum) in $($files.Count) file(s)" 'asset download_count, checksum files excluded'
        }
    }
} else { Add-Row 'Releases' (Format-Unreadable $rel.Text) "gh api repos/$slug/releases" }

# --- traffic (a token with push access reads it; it forgets after fourteen days)
foreach ($t in 'views', 'clones') {
    $tr = Invoke-Gh @('api', "repos/$slug/traffic/$t", '--jq', '{count,uniques}')
    if ($tr.Ok) { $o = $tr.Text | ConvertFrom-Json; Add-Row "Traffic $t, last 14 days" "$($o.count) ($($o.uniques) unique)" "gh api repos/$slug/traffic/$t" }
    else { Add-Row "Traffic $t, last 14 days" (Format-Unreadable $tr.Text) "gh api repos/$slug/traffic/$t" }
}

# --- the published pages and the store
$site = if ($null -ne $live -and $live.homepage) { ([string]$live.homepage).TrimEnd('/') } else { "https://$($Owner.ToLowerInvariant()).github.io/$Repo" }
foreach ($p in @(@('Landing', "$site/"), @('Landing, Russian', "$site/ru/"), @('Landing, Ukrainian', "$site/uk/"), @('Privacy page', "$site/privacy.html"), @('Sitemap', "$site/sitemap.xml"),
        @('Host-root robots.txt', "https://$($Owner.ToLowerInvariant()).github.io/robots.txt"), @('Play listing com.sza.tourist', 'https://play.google.com/store/apps/details?id=com.sza.tourist'))) {
    Add-Row $p[0] (Get-HttpStatus $p[1]) "HEAD $($p[1])"
}
$sitemapFile = Join-Path $root 'site/sitemap.xml'
if (Test-Path -LiteralPath $sitemapFile) { Add-Row 'Sitemap URLs (local file)' ([regex]::Matches((Read-PromotionText $sitemapFile), '<loc>').Count) 'site/sitemap.xml' }
else { Add-Row 'Sitemap URLs (local file)' 'not applicable (no site/sitemap.xml)' 'site/sitemap.xml' }

# --- owner-held counters
foreach ($c in 'Play Console installs', 'Search Console queries, impressions, clicks, indexed pages', 'Bing Webmaster queries and indexed pages') { Add-Row $c 'unknown (owner-held, not readable from here)' 'owner reads it in the console' }

# --- live fields against the positioning source (acceptance 12)
$agree = [Collections.Generic.List[string]]::new()
$posFile = Join-Path $root 'docs/POSITIONING.md'
if ($null -ne $live -and (Test-Path -LiteralPath $posFile)) {
    $derived = Get-PromotionTableRows (Read-PromotionText $posFile) '3. Derived fields'
    $d = if ($null -ne $derived -and $derived.Contains('github description')) { $derived['github description'][0] } else { $null }
    $t = if ($null -ne $derived -and $derived.Contains('github topics')) { $derived['github topics'][0] } else { $null }
    if ($null -eq $d -or $null -eq $t) { $agree.Add('docs/POSITIONING.md has no GitHub description or topics row') }
    else {
        $agree.Add("GitHub description: $(if ($d -eq [string]$live.description) { 'agrees with docs/POSITIONING.md' } else { 'DIFFERS from docs/POSITIONING.md' })")
        $a = @(($t -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Sort-Object)
        $b = @(@($live.topics) | Sort-Object)
        $agree.Add("GitHub topics: $(if (($a -join ',') -eq ($b -join ',')) { 'agree with docs/POSITIONING.md' } else { 'DIFFER from docs/POSITIONING.md' })")
    }
} else { $agree.Add('not compared (the live repository or docs/POSITIONING.md could not be read)') }

# --- write
$stamp = Get-Date -Format 'yyyy-MM-dd'
$utc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm') + ' UTC'
$kind = if ($Baseline) { 'baseline' } else { 'checkpoint' }
$name = "$stamp-$kind.md"
$body = [Collections.Generic.List[string]]::new()
$body.Add("# S0012 metrics $kind - $stamp")
$body.Add('')
$body.Add("Written by ``tools/promotion/write-checkpoint.ps1`` at $utc; every value was read by the script, none typed by hand. A counter that cannot be read is written as such, never estimated (canon PROMOTION.md section 7).")
$body.Add('')
$body.Add('| Counter | Value | How it was read |')
$body.Add('| --- | --- | --- |')
foreach ($r in $rows) { $body.Add($r) }
$body.Add('')
$body.Add('Live fields against `docs/POSITIONING.md`:')
$body.Add('')
foreach ($a in $agree) { $body.Add("- $a") }
$body.Add('')
$text = ($body -join "`n")
try {
    $null = New-Item -ItemType Directory -Force -Path $OutDir
    $target = Join-Path $OutDir $name
    [IO.File]::WriteAllText($target, $text, $script:PromotionUtf8)
} catch { Write-Host "write-checkpoint: COULD NOT WRITE ($($_.Exception.Message))"; exit 2 }
Write-Host "write-checkpoint: wrote $([IO.Path]::GetRelativePath($root, $target).Replace('\', '/')) ($unreadable unreadable)"
exit 0
