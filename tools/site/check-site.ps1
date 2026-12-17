#requires -Version 7.0
<#
.SYNOPSIS
    Checks the hosted pages under site/ before they are published (S0026 W1-W6, owner's order of 2026-11-13).
.DESCRIPTION
    The page groups, locales and addresses come from tools/site/deck.json, the one list that the generator
    (tools/site/build-site.ps1) also renders from. Held here, because nothing else reads the rendered pages:
      - every site/**/*.html page belongs to a deck group, and every deck page exists;
      - each page has one <h1>, a canonical link and og:url equal to its own published address (the directory form for
        a landing), the reciprocal hreflang set (en, ru, uk and x-default), the matching html lang, a share image, and
        JSON-LD that parses and carries no aggregateRating or review;
      - every relative href and src of every page resolves to a file under site/ (a directory link to its index.html);
      - the only mailto address is the contact of SITE-FAMILY-MAP rule 3, no page loads a third-party script, font or
        analytics origin, and none carries a keywords meta or FAQPage / HowTo markup (S0012 section 2.1);
      - the text of every page holds house style (no three dots, no long dash) and the shipped-fact rule of invariant 17
        (no soon / planned / beta wording in en, ru or uk);
      - each generated landing shows the application icon and the name of the deck, and its footer grid links every
        family tool of the deck;
      - sitemap.xml lists every deck page and nothing else, and robots.txt names the sitemap;
      - site/assets/sza-kit.css has the sha256 that site/assets/PROVENANCE.txt records;
      - every help page under help/<locale>/ (the in-app help, CONTEXT-HELP items F and G) carries noindex and its
        folder's language, resolves its links and keeps the text rules; each locale has its index, none is in sitemap.xml,
        and robots.txt does not block them;
      - tools/site/build-site.ps1 -Check finds no render target stale;
      - every deck and privacy page renders #themeBtn as icon-only (.gi-theme with no visible caption, localized aria-label and title, PAGE-STYLE 4.3 / 3.14).
    Runs on the Windows runner of .github/workflows/pages.yml and locally between releases.
.NOTES
    Exit codes: 0 PASS, 1 FAIL, 2 could not verify. The verdict line is the last line written.
#>
[CmdletBinding()]
param(
    [string]$Root = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$_fileDoCli = Join-Path $PSScriptRoot '..\filedo-cli.ps1'
if (Test-Path -LiteralPath $_fileDoCli -PathType Leaf) { . $_fileDoCli }
$site = Join-Path $Root 'site'
$deckPath = Join-Path $PSScriptRoot 'deck.json'
$manifestPath = Join-Path $PSScriptRoot 'release-manifest.json'
$changelogPath = Join-Path $Root 'CHANGELOG.md'
if (-not (Test-Path -LiteralPath $site -PathType Container)) { Write-Host "site-check: COULD NOT VERIFY (no site/ under $Root)"; exit 2 }
if (-not (Test-Path -LiteralPath $deckPath)) { Write-Host 'site-check: COULD NOT VERIFY (no tools/site/deck.json)'; exit 2 }
if (-not (Test-Path -LiteralPath $manifestPath)) { Write-Host 'site-check: COULD NOT VERIFY (no tools/site/release-manifest.json)'; exit 2 }
if (-not (Test-Path -LiteralPath $changelogPath)) { Write-Host 'site-check: COULD NOT VERIFY (no CHANGELOG.md)'; exit 2 }
$deck = [IO.File]::ReadAllText($deckPath, $utf8) | ConvertFrom-Json
$manifest = [IO.File]::ReadAllText($manifestPath, $utf8) | ConvertFrom-Json
$changelogText = [IO.File]::ReadAllText($changelogPath, $utf8)
if ([string]$manifest.version -notmatch '^\d\.\d{2}\.\d{4}\.\d{3}$' -or [string]$manifest.tag -ne "v$($manifest.version)" -or [string]$manifest.date -notmatch '^\d{4}-\d{2}-\d{2}$') {
    Write-Host 'site-check: COULD NOT VERIFY (invalid tools/site/release-manifest.json)'; exit 2
}
$changelogVersions = @([regex]::Matches($changelogText, '(?m)^## \[(\d+\.\d{2}\.\d{4}\.\d{3})\] - (\d{4}-\d{2}-\d{2})\s*$') | ForEach-Object { $_.Groups[1].Value })
if ($changelogVersions.Count -eq 0 -or $changelogText -notmatch '(?m)^## \[Unreleased\]') {
    Write-Host 'site-check: COULD NOT VERIFY (CHANGELOG.md missing [Unreleased] or dated sections)'; exit 2
}
$base = $deck.site.base
$locKeys = @('en', 'ar', 'bn', 'de', 'es', 'fr', 'hi', 'it', 'pt', 'ru', 'uk', 'ur', 'zh-Hans')

function Get-PageUrl([string]$Path) {
    if ($Path -eq 'index.html') { return $base }
    if ($Path.EndsWith('/index.html')) { return $base + $Path.Substring(0, $Path.Length - 'index.html'.Length) }
    return $base + $Path
}

$findings = New-Object System.Collections.Generic.List[string]
$expected = @{}   # relative path -> @{ Group; Loc }
foreach ($g in $deck.pages) { foreach ($k in $locKeys) { $expected[[string]$g.$k] = @{ Group = $g.id; Loc = $k } } }

$pages = @(Get-ChildItem -LiteralPath $site -Filter '*.html' -File -Recurse | Sort-Object FullName)
if ($pages.Count -eq 0) { Write-Host 'site-check: COULD NOT VERIFY (no pages)'; exit 2 }
$onDisk = @{}
foreach ($p in $pages) { $onDisk[[IO.Path]::GetRelativePath($site, $p.FullName).Replace('\', '/')] = $p }
$helpPages = @($onDisk.Keys | Where-Object { $_.StartsWith('help/') } | Sort-Object)
foreach ($rel in $onDisk.Keys) { if (-not $rel.StartsWith('help/') -and -not $expected.ContainsKey($rel)) { $findings.Add("${rel}: a page that no deck group names") } }
foreach ($rel in $expected.Keys) { if (-not $onDisk.ContainsKey($rel)) { $findings.Add("${rel}: named by the deck, missing under site/") } }

# Each hit of the canon grep is read: "as soon as" is a time word, not a promise, so it is the one exclusion; the
# Cyrillic words are whole words (скорость is a speed, not a promise).
# The control names a guide writes in bold are strings of the app in that locale (SITE-CHECKLIST section C; a renamed
# button must be renamed here). Read from the phone and watch string tables.
$resDir = @{
    en = 'values'; ar = 'values-ar'; bn = 'values-bn'; de = 'values-de'; es = 'values-es'
    fr = 'values-fr'; hi = 'values-hi'; it = 'values-it'; pt = 'values-pt'
    ru = 'values-ru'; uk = 'values-uk'; ur = 'values-ur'; 'zh-Hans' = 'values-b+zh+Hans'
}
$appStrings = @{}
foreach ($k in $locKeys) {
    $set = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
    foreach ($mod in @('phone', 'wear')) {
        $f = Join-Path $Root "$mod/src/main/res/$($resDir[$k])/strings.xml"
        if (Test-Path -LiteralPath $f) {
            [xml]$x = [IO.File]::ReadAllText($f, $utf8)
            foreach ($s in $x.resources.string) {
                $v = ([string]$s.InnerText).Trim()
                if ($v.Length -ge 2 -and $v.StartsWith('"') -and $v.EndsWith('"')) { $v = $v.Substring(1, $v.Length - 2) }
                $v = $v.Replace("\'", "'").Replace('\"', '"').Replace('\@', '@').Replace('\?', '?').Replace('\\', '\')
                if ($v) { [void]$set.Add($v) }
            }
        }
    }
    if ($set.Count -eq 0) { Write-Host "site-check: COULD NOT VERIFY (no app strings for $k)"; exit 2 }
    $appStrings[$k] = $set
}
$hedge = '(?i)(?<!\bas )\bsoon\b|\b(planned|upcoming|not yet|in development|will be added|experimental|beta)\b|\b(скоро|планируется|ещё не|бета|незабаром|планується)\b'
$allText = New-Object System.Text.StringBuilder

foreach ($rel in ($onDisk.Keys | Sort-Object)) {
    if (-not $expected.ContainsKey($rel)) { continue }
    $group = $expected[$rel].Group
    $loc = $expected[$rel].Loc
    $html = [IO.File]::ReadAllText($onDisk[$rel].FullName, $utf8)
    $url = Get-PageUrl $rel
    if (([regex]::Matches($html, '<h1[\s>]')).Count -ne 1) { $findings.Add("${rel}: not exactly one <h1>") }
    if (-not $html.Contains("<link rel=`"canonical`" href=`"$url`">")) { $findings.Add("${rel}: canonical is not $url") }
    if (-not $html.Contains("<meta property=`"og:url`" content=`"$url`">")) { $findings.Add("${rel}: og:url is not $url") }
    $wantDir = if ($loc -in @('ar', 'he', 'fa', 'ur')) { 'rtl' } else { 'ltr' }
    if ($html -notmatch "<html lang=`"$([regex]::Escape($loc))`"\s+dir=`"$wantDir`"") { $findings.Add("${rel}: html lang/dir is not $loc/$wantDir") }
    $gp = $deck.pages | Where-Object { $_.id -eq $group }
    foreach ($k in $locKeys) {
        if (-not $html.Contains("<link rel=`"alternate`" hreflang=`"$k`" href=`"$(Get-PageUrl ([string]$gp.$k))`">")) { $findings.Add("${rel}: missing hreflang $k") }
    }
    if (-not $html.Contains("<link rel=`"alternate`" hreflang=`"x-default`" href=`"$(Get-PageUrl ([string]$gp.en))`">")) { $findings.Add("${rel}: missing hreflang x-default") }
    if ($html -notmatch '<meta property="og:image" content="https://[^"]+">') { $findings.Add("${rel}: no og:image") }
    # DOC-EXTERNAL-QUALITY rule 5: a title under 60 and a description under 160 characters.
    $tm = [regex]::Match($html, '<title>([^<]*)</title>')
    if (-not $tm.Success -or [System.Net.WebUtility]::HtmlDecode($tm.Groups[1].Value).Length -ge 60) { $findings.Add("${rel}: title missing or 60 characters or longer") }
    $dm = [regex]::Match($html, '<meta name="description" content="([^"]*)">')
    if (-not $dm.Success -or [System.Net.WebUtility]::HtmlDecode($dm.Groups[1].Value).Length -ge 160) { $findings.Add("${rel}: description missing or 160 characters or longer") }
    if ($group -ne 'privacy') {
        foreach ($m in [regex]::Matches($html, '<strong>([^<]+)</strong>')) {
            if (-not $appStrings[$loc].Contains([System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value))) { $findings.Add("${rel}: bold name '$($m.Groups[1].Value)' is not a string of the app in $loc") }
        }
    }

    foreach ($m in [regex]::Matches($html, '<script type="application/ld\+json">([\s\S]*?)</script>')) {
        try { $null = $m.Groups[1].Value | ConvertFrom-Json }
        catch { $findings.Add("${rel}: JSON-LD does not parse") }
        if ($m.Groups[1].Value -match 'aggregateRating|"review"|"Review"') { $findings.Add("${rel}: JSON-LD carries a rating or review") }
    }
    if ($html -notmatch 'application/ld\+json') { $findings.Add("${rel}: no JSON-LD") }

    $dir = Split-Path -Parent $onDisk[$rel].FullName
    foreach ($m in [regex]::Matches($html, '\s(?:href|src)="([^"]+)"')) {
        $ref = $m.Groups[1].Value
        if ($ref -match '^(https?:|mailto:|#)') {
            if ($ref -match '^https?:' -and $ref -notmatch '^https://(serzhyale\.github\.io|(?:knc\.)?sza\.od\.ua|github\.com|open-meteo\.com|play\.google\.com)(/|$)') { $findings.Add("${rel}: link to an origin the privacy page does not name: $ref") }
            continue
        }
        $target = Join-Path $dir (($ref -split '[#?]')[0])
        if (Test-Path -LiteralPath $target -PathType Container) { $target = Join-Path $target 'index.html' }
        if (-not (Test-Path -LiteralPath $target)) { $findings.Add("${rel}: $ref does not resolve under site/") }
    }
    foreach ($m in [regex]::Matches($html, 'mailto:([^"]+)"')) {
        if ($m.Groups[1].Value -ne $deck.site.mail) { $findings.Add("${rel}: mailto:$($m.Groups[1].Value) is not the contact $($deck.site.mail)") }
    }
    if ($html -match '<script[^>]+src=|<link[^>]+href="https?://fonts\.|google-analytics|googletagmanager|gtag\(|utm_') { $findings.Add("${rel}: a third-party script, font or tracking marker") }
    if ($html -match '<meta name="keywords"|FAQPage|HowTo') { $findings.Add("${rel}: keywords meta or FAQPage / HowTo markup") }

    $text = [regex]::Replace($html, '<script[\s\S]*?</script>|<style[\s\S]*?</style>|<!--[\s\S]*?-->|<[^>]+>', ' ')
    $text = [System.Net.WebUtility]::HtmlDecode($text)
    if ($text.Contains('...') -or $text.Contains([string][char]0x2026)) { $findings.Add("${rel}: three dots in the text (house style is ..)") }
    if ($text.Contains([string][char]0x2014) -or $text.Contains([string][char]0x2013)) { $findings.Add("${rel}: a long dash in the text (house style is a plain hyphen)") }
    foreach ($m in [regex]::Matches($text, $hedge)) { $findings.Add("${rel}: shipped-fact rule, hedge wording '$($m.Value)'") }
    [void]$allText.AppendLine($text)

    if ($group -eq 'landing') {
        if ($html -notmatch '<img class="product-icon" src="[^"]*assets/icon-512\.png"[^>]* alt="">') { $findings.Add("${rel}: no application icon in the identity block") }
        if ($html -notmatch "<p class=`"product-name`">$([regex]::Escape($deck.site.brand))</p>") { $findings.Add("${rel}: identity block name is not '$($deck.site.brand)'") }
        foreach ($f in $deck.family) {
            if (-not $html.Contains("<a href=`"$($f.url)`" rel=`"noopener`"><b>")) { $findings.Add("${rel}: footer grid lacks $($f.url)") }
        }
        if (([regex]::Matches($html, '<div class="tools-grid">[\s\S]*?</div>')).Count -ne 1) { $findings.Add("${rel}: not exactly one footer grid") }
        if ($html -match 'api\.github\.com') { $findings.Add("${rel}: calls api.github.com (release facts must be build-time)") }
        $appLd = $null
        foreach ($m in [regex]::Matches($html, '<script type="application/ld\+json">([\s\S]*?)</script>')) {
            try {
                $obj = $m.Groups[1].Value | ConvertFrom-Json
                if ($obj.'@type' -in @('MobileApplication', 'SoftwareApplication')) { $appLd = $obj }
            } catch { }
        }
        if ($null -eq $appLd -or [string]$appLd.softwareVersion -ne [string]$manifest.version) {
            $findings.Add("${rel}: JSON-LD softwareVersion is not '$($manifest.version)'")
        }
        if ($null -eq $appLd -or [string]$appLd.downloadUrl -ne [string]$manifest.latestUrl) {
            $findings.Add("${rel}: JSON-LD downloadUrl is not '$($manifest.latestUrl)'")
        }
        if ($manifest.channels.play.live -ne $true -and $html -match 'play\.google\.com') {
            $findings.Add("${rel}: links play.google.com while channels.play.live is false")
        }
    }

    if ($group -ne 'privacy') {
        $validAssetUrls = @($manifest.assets.phone.url, $manifest.assets.phone.sha256Url, $manifest.assets.wear.url, $manifest.assets.wear.sha256Url)
        $dlMatches = [regex]::Matches($html, 'https://github\.com/[^"''\s<>]+/releases/download/(v[^/"''\s<>]+)/[^"''\s<>]+')
        if ($dlMatches.Count -gt 0) {
            if (-not $html.Contains([string]$manifest.latestUrl)) {
                $findings.Add("${rel}: versioned release download link without durable fallback '$($manifest.latestUrl)'")
            }
            foreach ($dm2 in $dlMatches) {
                if ($dm2.Groups[1].Value -ne [string]$manifest.tag -or $validAssetUrls -notcontains $dm2.Value) {
                    $findings.Add("${rel}: release download link '$($dm2.Value)' does not match manifest $($manifest.tag)")
                }
            }
        }
        foreach ($tm2 in [regex]::Matches($html, 'https://github\.com/[^"''\s<>]+/releases/tag/v(\d+\.\d{2}\.\d{4}\.\d{3})')) {
            if ($changelogVersions -notcontains $tm2.Groups[1].Value) {
                $findings.Add("${rel}: release tag link 'v$($tm2.Groups[1].Value)' is not in CHANGELOG.md")
            }
        }
    }

    if ($group -eq 'trust') {
        $i1 = $html.IndexOf('<h2 id="what">')
        $i2 = $html.IndexOf('<h2 id="why">')
        $i3 = $html.IndexOf('<h2 id="steps">')
        $i4 = $html.IndexOf('<h2 id="never">')
        if ($i1 -lt 0 -or $i2 -le $i1 -or $i3 -le $i2 -or $i4 -le $i3) {
            $findings.Add("${rel}: INSTALL-TRUST four sections (what, why, steps, never) missing or out of order")
        }
        foreach ($wm in [regex]::Matches($text, '(?i)\b(?:turn off|disable)\s+(?:Play Protect|antivirus|device security|device protection)\b')) {
            $prefStart = [Math]::Max(0, $wm.Index - 40)
            $pref = $text.Substring($prefStart, $wm.Index - $prefStart)
            if ($pref -notmatch '(?i)\b(?:never|do not|don''t|no)\b') {
                $findings.Add("${rel}: INSTALL-TRUST rule 4 violation '$($wm.Value)'")
            }
        }
    }

    if ($group -eq 'changelog') {
        if (-not $html.Contains([string]$manifest.version)) {
            $findings.Add("${rel}: missing manifest version '$($manifest.version)'")
        }
        if ($html -notmatch '<time\b[^>]*datetime="\d{4}-\d{2}-\d{2}"') {
            $findings.Add("${rel}: missing dated <time> element")
        }
        if ($html -match '\[Unreleased\]|>Unreleased<') {
            $findings.Add("${rel}: leaks [Unreleased] heading")
        }
    }

    $tbMatches = [regex]::Matches($html, '<button\b([^>]*\bid="themeBtn"[^>]*)>([\s\S]*?)</button>')
    if ($tbMatches.Count -ne 1) {
        $findings.Add("${rel}: expected 1 #themeBtn, found $($tbMatches.Count)")
    }
    else {
        $tbAttrs = $tbMatches[0].Groups[1].Value
        $tbInner = $tbMatches[0].Groups[2].Value
        if ($tbAttrs -notmatch '\baria-label="[^"]+"') { $findings.Add("${rel}: #themeBtn lacks non-empty aria-label") }
        if ($tbAttrs -notmatch '\btitle="[^"]+"') { $findings.Add("${rel}: #themeBtn lacks non-empty title") }
        if ($tbInner -notmatch '<span class="gi gi-theme" aria-hidden="true"></span>') { $findings.Add("${rel}: #themeBtn lacks .gi-theme glyph") }
        $tbText = ([regex]::Replace($tbInner, '<[^>]+>', '')).Trim()
        if ($tbText.Length -gt 0) { $findings.Add("${rel}: #themeBtn carries visible text '$tbText' (PAGE-STYLE 4.3 / 3.14 requires icon-only)") }
    }
}

# The in-app help copied to help/<locale>/ (S0057, CONTEXT-HELP items F and G): not deck pages, so no canonical,
# hreflang or JSON-LD is owed; each page carries noindex, matches its folder's language, resolves every link and keeps
# the text rules, and every locale has its index.
foreach ($k in $locKeys) { if (-not $onDisk.ContainsKey("help/$k/index.html")) { $findings.Add("help/${k}/index.html: missing help index") } }
foreach ($rel in $helpPages) {
    $parts = $rel.Split('/')
    $html = [IO.File]::ReadAllText($onDisk[$rel].FullName, $utf8)
    if ($parts.Count -ne 3 -or $parts[1] -notin $locKeys) { $findings.Add("${rel}: a help page outside help/<locale>/"); continue }
    $hLoc = $parts[1]
    $hDir = if ($hLoc -in @('ar', 'he', 'fa', 'ur')) { 'rtl' } else { 'ltr' }
    if ($html -notmatch "<html lang=`"$([regex]::Escape($hLoc))`"\s+dir=`"$hDir`"") { $findings.Add("${rel}: html lang/dir is not $hLoc/$hDir") }
    if (([regex]::Matches($html, '<h1[\s>]')).Count -ne 1) { $findings.Add("${rel}: not exactly one <h1>") }
    if (([regex]::Matches($html, '<meta name="robots" content="noindex">')).Count -ne 1) { $findings.Add("${rel}: no single noindex tag (CONTEXT-HELP item G)") }
    $dir = Split-Path -Parent $onDisk[$rel].FullName
    foreach ($m in [regex]::Matches($html, '\s(?:href|src)="([^"]+)"')) {
        $ref = $m.Groups[1].Value
        if ($ref.StartsWith('#')) { continue }
        if ($ref -match '^[a-z][a-z0-9+.-]*:') { $findings.Add("${rel}: a help page links out of the site: $ref"); continue }
        $target = Join-Path $dir (($ref -split '[#?]')[0])
        if (Test-Path -LiteralPath $target -PathType Container) { $target = Join-Path $target 'index.html' }
        if (-not (Test-Path -LiteralPath $target)) { $findings.Add("${rel}: $ref does not resolve under site/") }
    }
    if ($html -match '<script[^>]+src=|google-analytics|googletagmanager|gtag\(|utm_') { $findings.Add("${rel}: a third-party script or tracking marker") }
    $text = [regex]::Replace($html, '<script[\s\S]*?</script>|<style[\s\S]*?</style>|<!--[\s\S]*?-->|<[^>]+>', ' ')
    $text = [System.Net.WebUtility]::HtmlDecode($text)
    if ($text.Contains('...') -or $text.Contains([string][char]0x2026)) { $findings.Add("${rel}: three dots in the text (house style is ..)") }
    if ($text.Contains([string][char]0x2014) -or $text.Contains([string][char]0x2013)) { $findings.Add("${rel}: a long dash in the text (house style is a plain hyphen)") }
    foreach ($m in [regex]::Matches($text, $hedge)) { $findings.Add("${rel}: shipped-fact rule, hedge wording '$($m.Value)'") }
}

$sitemapPath = Join-Path $site 'sitemap.xml'
if (Test-Path -LiteralPath $sitemapPath) {
    $listed = @([regex]::Matches([IO.File]::ReadAllText($sitemapPath, $utf8), '<loc>([^<]+)</loc>') | ForEach-Object { $_.Groups[1].Value })
    foreach ($u in $listed) { if ($u.StartsWith("${base}help/")) { $findings.Add("sitemap.xml: $u is a help page (CONTEXT-HELP item G keeps it out)") } }
    $want = @($expected.Keys | ForEach-Object { Get-PageUrl $_ })
    foreach ($u in $want) { if ($listed -notcontains $u) { $findings.Add("sitemap.xml: $u is not listed") } }
    foreach ($u in $listed) { if ($want -notcontains $u) { $findings.Add("sitemap.xml: $u is not a page") } }
}
else { $findings.Add('sitemap.xml: missing') }
$robotsPath = Join-Path $site 'robots.txt'
if (-not (Test-Path -LiteralPath $robotsPath) -or -not ([IO.File]::ReadAllText($robotsPath, $utf8).Contains("Sitemap: ${base}sitemap.xml"))) {
    $findings.Add('robots.txt: missing or does not name the sitemap')
}
else {
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($robotsPath, $utf8), '(?im)^\s*Disallow:\s*(\S+)')) {
        $v = $m.Groups[1].Value
        if ($v -eq '/' -or $v -match '(^|/)help(/|$)') { $findings.Add("robots.txt: 'Disallow: $v' blocks the help pages, which stay crawlable (CONTEXT-HELP item G)") }
    }
}

$kit = Join-Path $site 'assets/sza-kit.css'
$provenance = Join-Path $site 'assets/PROVENANCE.txt'
if ((Test-Path -LiteralPath $kit) -and (Test-Path -LiteralPath $provenance)) {
    $recorded = [regex]::Match([IO.File]::ReadAllText($provenance, $utf8), 'sza-kit\.css sha256 ([0-9a-f]{64})').Groups[1].Value
    $actual = if (Get-Command Get-FileDoSha256 -ErrorAction SilentlyContinue) { Get-FileDoSha256 -Path $kit } else { (Get-FileHash -LiteralPath $kit -Algorithm SHA256).Hash.ToLowerInvariant() }
    if ($recorded -ne $actual) { $findings.Add("assets/sza-kit.css: sha256 $actual, PROVENANCE.txt records '$recorded'") }
}
else { $findings.Add('assets/sza-kit.css or assets/PROVENANCE.txt: missing') }

$generator = Join-Path $PSScriptRoot 'build-site.ps1'
$genOut = & pwsh -NoProfile -File $generator -Check -Root $Root 2>&1
$genExit = $LASTEXITCODE
if ($genExit -ne 0) {
    foreach ($line in @($genOut)) { if ("$line".Trim()) { $findings.Add("generator: $line") } }
}

foreach ($f in $findings) { Write-Host "FAIL: $f" }
if ($findings.Count) { Write-Host "site-check: FAIL ($($findings.Count) finding(s) in $($pages.Count) page(s))"; exit 1 }
Write-Host "site-check: PASS ($($pages.Count) pages, $($expected.Count) deck pages, $($helpPages.Count) help pages, sitemap, kit hash and generator staleness)"
exit 0
