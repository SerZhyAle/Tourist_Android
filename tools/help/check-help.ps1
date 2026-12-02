#requires -Version 7.0
<#
.SYNOPSIS
    The help gate (S0014, CONTEXT-HELP rule 19 and conformance rung 1 and the static half of rung 2).

.DESCRIPTION
    Counts surfaces against the help map and the map against the pages, and fails on:
      - a surface the product draws that has no row in the map, and a row that names no surface;
      - a form that is not built (layer, both), a page row without a help id, an inherit row without a
        parent, a none / inherit / ask-off row without a reason;
      - a page missing in a shipped locale, a screenshot or its capture record missing, a capture older than the
        layouts or the strings it shows (screenshot freshness), an element of the map that is not on the page
        or not in the capture;
      - a page that breaks the anatomy of rule 8, a request to any origin (an http reference outside an
        <a href>, a remote script, font or image), a missing lang, dir or referrer meta, a missing alt;
      - a page without the product's help.head picture before its title or without its favicon (CONTEXT-HELP 0.6 item
        Q), an element entry without the ICON-SET glyph its map row names, or with one it does not name (item R);
      - a link that does not resolve (file, or fragment of a page);
      - prose that promises what is not built, or breaks the house text style (.. never ..., plain hyphen);
      - a WebView that could load the network or run script, or help code that opens a connection;
      - the port ledger's mapping to help (S0049, PORT-LEDGER 0.1 rule 2): a `docs` entry of a ledger row that is
        malformed, names no page of the map, or names a file that does not exist; a page of the map that no row
        names, unless docs/help/help.config.json lists it under portedBehaviour.exemptPages with a reason; an
        exemption that is unknown, has no reason, or that a row now contradicts.
    Over-claim words are advisories for the owner's wording review, not failures.

    Accepted debt lives in docs/help/baseline.json and may only fall (CHECK-BASELINE): a finding the baseline does
    not list fails; a baseline entry with no finding any more fails until it is removed.

    Exit codes (CHECK-VERDICT section 2): 0 PASS, 1 FAIL, 2 COULD NOT VERIFY. The last line printed is the verdict.
#>
[CmdletBinding()]
param(
    # Rung 2's freshness (a capture older than the layouts or strings it shows) becomes an advisory: for the unit-test
    # run, where a layout change by another ticket must not turn the build red before a device is at hand. The release
    # pre-flight runs the gate without it.
    [switch]$SkipFreshness,
    # The port ledger whose `docs` mapping is checked; defaults to docs/port-ledger.jsonl (a path is for trying the gate on a copy).
    [string]$Ledger
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

$findings = New-Object System.Collections.Generic.List[object]
$advisories = New-Object System.Collections.Generic.List[string]
function Add-Finding([string]$Key, [string]$Text) { $findings.Add([pscustomobject]@{ Key = $Key; Text = $Text }) }

try {
    $map = Read-HelpMap
    $locales = Get-ShippedLocales
} catch {
    Write-Host "help-check: COULD NOT VERIFY ($($_.Exception.Message))"
    exit 2
}

$surfaces = @($map.surfaces)
$androidNs = 'http://schemas.android.com/apk/res/android'
$basePackage = 'com.sza.tourist'

# ---------------------------------------------------------------- 1. surfaces enumerated from the source of truth
$enumerated = @{}   # fully qualified host -> kind
$manifest = New-Object System.Xml.XmlDocument
$manifest.Load((Join-Path $script:PhoneMain 'AndroidManifest.xml'))
function Resolve-Name([string]$n) { if ($n.StartsWith('.')) { return $basePackage + $n } else { return $n } }
foreach ($a in $manifest.SelectNodes('//activity')) { $enumerated[(Resolve-Name $a.GetAttribute('name', $androidNs))] = 'activity' }
foreach ($r in $manifest.SelectNodes('//receiver')) {
    $isWidget = $false
    foreach ($m in $r.SelectNodes('meta-data')) { if ($m.GetAttribute('name', $androidNs) -eq 'android.appwidget.provider') { $isWidget = $true } }
    if ($isWidget) { $enumerated[(Resolve-Name $r.GetAttribute('name', $androidNs))] = 'widget' }
}

$builderSites = @{}  # fully qualified top class -> count of dialog builders outside a DialogFragment
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:PhoneMain 'java') -Recurse -Filter '*.kt') {
    $text = Get-Content -LiteralPath $f.FullName -Raw -Encoding utf8
    $pkg = if ($text -match '(?m)^package\s+([\w.]+)') { $Matches[1] } else { '' }
    $dialogClasses = [regex]::Matches($text, '(?m)^\s*(?:@\w+(?:\([^)]*\))?\s*)*class\s+(\w+)\s*(?:\([^)]*\))?\s*:\s*[^{\n]*DialogFragment\(')
    foreach ($m in $dialogClasses) { $enumerated["$pkg.$($m.Groups[1].Value)"] = 'dialog' }
    $builders = [regex]::Matches($text, '(MaterialAlertDialogBuilder|AlertDialog\.Builder)\(').Count
    if ($builders -gt 0 -and $dialogClasses.Count -eq 0) {
        $top = if ($text -match '(?m)^(?:\w+\s+)*(?:class|object)\s+(\w+)') { $Matches[1] } else { $null }
        if ($top) { $builderSites["$pkg.$top"] = $builders }
    }
}

# The phone's rows: a row of the watch app (app: wear, S0061) names a class of the wear module and is judged in 1b.
$watchRows = @($surfaces | Where-Object { (Get-Prop $_ 'app') -eq 'wear' })
$hostRows = @($surfaces | Where-Object { (Get-Prop $_ 'app') -ne 'wear' -and (Get-Prop $_ 'host') })
$rowHosts = @($hostRows | ForEach-Object { ([string]$_.host) })
foreach ($h in $enumerated.Keys) {
    if ($rowHosts -notcontains $h) { Add-Finding "surface-without-row:$h" "The product draws $h ($($enumerated[$h])) and the help map has no row for it." }
}
foreach ($site in $builderSites.Keys) {
    $n = @($rowHosts | Where-Object { $_.StartsWith("$site#") }).Count
    if ($n -lt $builderSites[$site]) { Add-Finding "dialog-without-row:$site" "$site builds $($builderSites[$site]) dialog(s) and the map has $n row(s) for them (Class#member)." }
}
foreach ($row in $hostRows) {
    $h = [string]$row.host
    if ($h.Contains('#')) {
        $cls = $h.Split('#')[0]
        if (-not $builderSites.ContainsKey($cls)) { Add-Finding "row-without-surface:$($row.id)" "Row $($row.id) names $h, which is not a dialog call site in the source." }
    } elseif (-not $enumerated.ContainsKey($h)) {
        Add-Finding "row-without-surface:$($row.id)" "Row $($row.id) names $h, which the product no longer draws."
    }
}
$ids = @($surfaces | ForEach-Object { $_.id })
if (@($ids | Group-Object | Where-Object Count -gt 1).Count -gt 0) { Add-Finding 'duplicate-surface-id' 'Two rows of the map share an id.' }

# ---------------------------------------------------------------- 1b. the watch app's screens (S0061, CONTEXT-HELP 0.4 items L and M)
# A Wear OS screen is a surface. The watch carries no help button and answers no key, so each of its rows is `inherit`
# (from the phone surface of the same program, whose page names the screen) or `none` (a confirmation whose text is its
# whole explanation); a `page` row would promise a page the watch cannot show. The surfaces are enumerated from the wear
# source, as the phone's are from its manifest: every navigation route of WearRoutes, every public top-level composable
# of ui/apps that ends in Screen, Sheet, Page, Overlay or Dialog, and every StandardWearAlertDialog call site.
$watchHosts = @{}    # fully qualified composable -> its name
$watchSites = @{}    # fully qualified top composable of a file -> its number of confirmation dialogs
$wearJava = Join-Path $script:WearMain 'java'
$wearRoutes = @{}    # route value -> constant name
foreach ($routesFileName in @('WearRoutes.kt', 'SettingsRoutes.kt')) {
    $routesFile = Get-ChildItem -LiteralPath $wearJava -Recurse -Filter $routesFileName | Select-Object -First 1
    if ($routesFile) {
        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $routesFile.FullName -Raw -Encoding utf8), 'const\s+val\s+(\w+)\s*=\s*"([^"]+)"')) { $wearRoutes[$m.Groups[2].Value] = $m.Groups[1].Value }
    }
}
foreach ($f in Get-ChildItem -LiteralPath $wearJava -Recurse -Filter '*.kt') {
    $text = Get-Content -LiteralPath $f.FullName -Raw -Encoding utf8
    $pkg = if ($text -match '(?m)^package\s+([\w.]+)') { $Matches[1] } else { '' }
    if ($f.FullName -match '[\\/]ui[\\/](?:apps|settings|onboarding|brand)[\\/]') {
        foreach ($m in [regex]::Matches($text, '(?m)^@Composable(?:\s*@\w+(?:\([^)]*\))?)*\s*fun\s+(\w+(?:Screen|Sheet|Page|Overlay|Dialog))\s*\(')) { $watchHosts["$pkg.$($m.Groups[1].Value)"] = $m.Groups[1].Value }
    }
    if ($f.Name -ne 'StandardWearAlertDialog.kt') {
        $dialogs = [regex]::Matches($text, '(?m)^\s+StandardWearAlertDialog\(').Count
        if ($dialogs -gt 0) {
            $top = [regex]::Match($text, '(?m)^fun\s+(\w+)\s*\(')
            if ($top.Success) { $watchSites["$pkg.$($top.Groups[1].Value)"] = $dialogs }
            else { Add-Finding "watch-dialog-site:$($f.Name)" "$($f.Name) builds $dialogs confirmation dialog(s) outside a public top-level composable the gate can name." }
        }
    }
}
$watchRowHosts = @($watchRows | Where-Object { Get-Prop $_ 'host' } | ForEach-Object { [string]$_.host })
$watchRowRoutes = @($watchRows | Where-Object { Get-Prop $_ 'route' } | ForEach-Object { [string]$_.route })
foreach ($h in $watchHosts.Keys) {
    if ($watchRowHosts -notcontains $h) { Add-Finding "watch-surface-without-row:$h" "The watch app draws $h and the help map has no row for it (CONTEXT-HELP 0.4 item L)." }
}
foreach ($r in $wearRoutes.Keys) {
    if ($watchRowRoutes -notcontains $r) { Add-Finding "watch-route-without-row:$r" "The watch app routes '$r' ($($wearRoutes[$r])) and no row of the help map names that route." }
}
foreach ($site in $watchSites.Keys) {
    $n = @($watchRowHosts | Where-Object { $_.StartsWith("$site#") }).Count
    if ($n -lt $watchSites[$site]) { Add-Finding "watch-dialog-without-row:$site" "$site builds $($watchSites[$site]) confirmation dialog(s) and the map has $n row(s) for them (Class#member)." }
}
$wearEn = Read-WearStrings 'en'
foreach ($row in $watchRows) {
    $id = $row.id
    $h = [string](Get-Prop $row 'host' '')
    if (-not $h) { Add-Finding "watch-no-host:$id" "Watch row $id names no host." }
    elseif ($h.Contains('#')) {
        if (-not $watchSites.ContainsKey($h.Split('#')[0])) { Add-Finding "watch-row-without-surface:$id" "Watch row $id names $h, which is not a confirmation dialog call site of the watch source." }
    }
    elseif (-not $watchHosts.ContainsKey($h)) { Add-Finding "watch-row-without-surface:$id" "Watch row $id names $h, which the watch app no longer draws." }
    $route = Get-Prop $row 'route'
    if ($route -and -not $wearRoutes.ContainsKey([string]$route)) { Add-Finding "watch-route-unknown:$id" "Watch row $id names the route '$route', which WearRoutes does not declare." }
    $form = Get-Prop $row 'form' ''
    if ($form -notin @('inherit', 'none')) { Add-Finding "watch-form:$id" "Watch row $id has form '$form'; the watch shows no page, so its rows are inherit or none (CONTEXT-HELP 0.4 item L)." }
    if ($form -eq 'inherit') {
        if (-not (Get-Prop $row 'anchor')) { Add-Finding "watch-no-anchor:$id" "Watch row $id inherits and names no anchor: the entry of the companion page that names this screen (CONTEXT-HELP 0.4 item M)." }
        $res = Get-Prop $row 'nameRes'
        if (-not $res) { Add-Finding "watch-no-name:$id" "Watch row $id inherits and names no nameRes: the watch string the companion page must carry." }
        elseif (-not $wearEn.ContainsKey([string]$res)) { Add-Finding "watch-name-unknown:$id" "Watch row $id names the watch string '$res', which wear/src/main/res/values/strings.xml does not declare." }
    }
}

# ---------------------------------------------------------------- 2. forms, reasons, parents
foreach ($row in $surfaces) {
    $form = Get-Prop $row 'form' ''
    switch ($form) {
        'page' {
            if (-not (Get-Prop $row 'help')) { Add-Finding "page-without-help:$($row.id)" "Row $($row.id) is a page and has no help id." }
            if (@(Get-Prop $row 'elements' @()).Count -eq 0) { Add-Finding "page-without-elements:$($row.id)" "Row $($row.id) lists no elements." }
            # S0061: an element that explains something on the watch is no part of the phone's screenshot
            foreach ($e in @(Get-Prop $row 'elements' @())) {
                $on = Get-Prop $e 'on'
                if ($null -eq $on) { continue }
                if ($on -ne 'watch') { Add-Finding "element-on:$($row.id)#$($e.anchor)" "Element $($e.anchor) of $($row.id) has on='$on'; the only value built is 'watch'." }
                if ((Get-Prop $e 'shot' $true) -ne $false -or (Get-Prop $e 'view')) { Add-Finding "element-on-shot:$($row.id)#$($e.anchor)" "Element $($e.anchor) of $($row.id) is on the watch, so it has shot: false and no view." }
                if (@($watchRows | Where-Object { (Get-Prop $_ 'parent') -eq $row.id -and (Get-Prop $_ 'anchor') -eq $e.anchor }).Count -eq 0) {
                    Add-Finding "element-on-unused:$($row.id)#$($e.anchor)" "Element $($e.anchor) of $($row.id) is on the watch and no watch row inherits from it."
                }
            }
        }
        'inherit' {
            $parent = Get-Prop $row 'parent'
            if (-not $parent -or $ids -notcontains $parent) { Add-Finding "inherit-without-parent:$($row.id)" "Row $($row.id) inherits from '$parent', which is not a row." }
            if (-not (Get-Prop $row 'reason')) { Add-Finding "no-reason:$($row.id)" "Row $($row.id) inherits and gives no reason." }
        }
        'none' { if (-not (Get-Prop $row 'reason')) { Add-Finding "no-reason:$($row.id)" "Row $($row.id) is none and gives no reason." } }
        default { Add-Finding "form-not-built:$($row.id)" "Row $($row.id) has form '$form'; this product builds page, inherit and none." }
    }
    if ((Get-Prop $row 'ask') -eq 'off' -and -not (Get-Prop $row 'reason')) { Add-Finding "no-reason:$($row.id)" "Row $($row.id) turns the ask off and gives no reason." }
}
# a page row with no help id is already a finding above; leaving it out here keeps the gate from stopping on the missing member
$pageRows = @($surfaces | Where-Object { (Get-Prop $_ 'form') -eq 'page' -and (Get-Prop $_ 'help') })
$helpIds = @($pageRows | ForEach-Object { $_.help })
foreach ($row in @($surfaces | Where-Object { (Get-Prop $_ 'form') -eq 'inherit' })) {
    $p = @($surfaces | Where-Object { $_.id -eq (Get-Prop $row 'parent') })[0]
    if ($p -and (Get-Prop $p 'form') -eq 'none') { Add-Finding "inherit-from-none:$($row.id)" "Row $($row.id) inherits from $($p.id), which has no help." }
    $anchor = Get-Prop $row 'anchor'
    if ($anchor -and $p -and (Get-Prop $p 'form') -eq 'page' -and @($p.elements | Where-Object { $_.anchor -eq $anchor }).Count -eq 0) {
        Add-Finding "inherit-anchor:$($row.id)" "Row $($row.id) points at anchor '$anchor', which is not an element of $($p.id)."
    }
}

# ---------------------------------------------------------------- 3. locale parity, pages, screenshots, captures
$assetLocales = @(Get-ChildItem -LiteralPath $script:AssetHelp -Directory | ForEach-Object Name)
foreach ($l in $assetLocales) { if ($locales -notcontains $l) { Add-Finding "orphan-locale:$l" "assets/help/$l exists but the UI ships no '$l' locale." } }
foreach ($loc in $locales) {
    foreach ($key in @('help_action', 'help_title', 'help_close', 'help_page_missing')) {
        if ($loc -ne 'en' -and -not (Read-Strings $loc).ContainsKey($key)) { Add-Finding "string-parity:${loc}:$key" "values-$loc has no '$key'." }
    }
}

$layoutsNow = Get-LayoutsHash
$stringsNow = @{}
foreach ($loc in $locales) { $stringsNow[$loc] = Get-StringsHash $loc }
$titleOf = @{}
$appNameOf = @{}
foreach ($loc in $locales) {
    $s = Read-Strings $loc
    $appNameOf[$loc] = $s['app_name']
    foreach ($row in $pageRows) {
        $res = Get-Prop $row 'nameRes'
        $titleOf["$loc/$($row.help)"] = if ($res -and $s.ContainsKey($res)) { $s[$res] } else { $row.name }
    }
}

$checkedLinks = 0
foreach ($loc in $locales) {
    $dir = Join-Path $script:AssetHelp $loc
    $expected = @($helpIds) + @('index')
    foreach ($helpId in $expected) {
        $file = Join-Path $dir "$helpId.html"
        if (-not (Test-Path -LiteralPath $file)) { Add-Finding "page-missing:$loc/$helpId" "No page $loc/$helpId.html (rule 13: a page in every shipped locale)."; continue }
        $html = Get-Content -LiteralPath $file -Raw -Encoding utf8
        $tag = "$loc/$helpId"

        # rule 12: no request to any origin, no script from outside
        $withoutAnchors = [regex]::Replace($html, '<a\s[^>]*href="[^"]*"[^>]*>', '<a>')
        if ($withoutAnchors -match 'https?://') { Add-Finding "remote-reference:$tag" "$tag.html names an http(s) address outside an <a href> (rule 12)." }
        if ($html -match '<script[^>]+\ssrc=') { Add-Finding "remote-script:$tag" "$tag.html loads a script file." }
        if ($html -match '<link[^>]+href="https?:') { Add-Finding "remote-link:$tag" "$tag.html links a remote stylesheet or font." }
        if ($html -match '<form\b|<iframe\b|<embed\b|<object\b') { Add-Finding "active-content:$tag" "$tag.html embeds a form, frame or object." }
        if ($html -notmatch '<meta name="referrer" content="no-referrer">') { Add-Finding "no-referrer:$tag" "$tag.html lacks the no-referrer meta." }
        $expectedDir = if ($loc -in @('ar', 'he', 'fa', 'ur')) { 'rtl' } else { 'ltr' }
        if ($html -notmatch "<html lang=`"$([regex]::Escape($loc))`" dir=`"$expectedDir`">") { Add-Finding "lang-dir:$tag" "$tag.html lacks lang=`"$loc`" and dir=`"$expectedDir`"." }
        if ($html -match 'http-equiv="refresh"') { Add-Finding "refresh:$tag" "$tag.html redirects by script or meta." }

        # CONTEXT-HELP 0.7 section 12 (TOURST-0097, TOURST-0110): the product's help.head picture before the title, empty alt
        # where the product name is visible beside the heading (index and home) and the full name where only the surface is named.
        $expectedHeadAlt = if ($helpId -eq 'index' -or $titleOf[$tag] -eq $appNameOf[$loc]) { '' } else { [System.Net.WebUtility]::HtmlEncode($appNameOf[$loc]) }
        if ($html -notmatch ('<h1><img class="help-head" src="\.\./tourist-mark\.svg"[^>]* alt="' + [regex]::Escape($expectedHeadAlt) + '">')) { Add-Finding "head-picture:$tag" "$tag.html lacks help.head picture with alt='$expectedHeadAlt' before its title (CONTEXT-HELP 0.7 section 12)." }
        if ($html -notmatch '<link rel="icon" href="\.\./tourist-mark\.svg"') { Add-Finding "favicon:$tag" "$tag.html does not name the product's favicon (CONTEXT-HELP 0.6 item Q)." }

        # house style and promises (the visible text; element ids and css names are not prose)
        $visible = [System.Net.WebUtility]::HtmlDecode(([regex]::Replace($html, '<script.*?</script>|<[^>]+>', ' ')))
        if ($visible -match '\.\.\.|…') { Add-Finding "style-ellipsis:$tag" "$tag.html has '...' or the ellipsis character (house style: two dots)." }
        if ($visible -match '[—–]') { Add-Finding "style-dash:$tag" "$tag.html has an em or en dash (house style: a plain hyphen)." }
        # whole words only: "скорость" (speed) is not "скоро" (soon)
        if ($visible -match '(?i)(?<!\p{L})(coming soon|planned|not yet|in development|скоро|планируется|ещё не|еще не|планується|поки що не|ще не)(?!\p{L})') {
            Add-Finding "promise:$tag" "$tag.html promises something not built ('$($Matches[0])') (invariant 17)."
        }
        if ($visible -match '(?i)waterproof|water-resistant|certified|guarantee|rescue service|emergency service|водонепроница|влагозащищ|сертифициров|гарантир|спасательн|водонепроник|вологозахищ|сертифіков|гарантує|рятувальн') {
            $advisories.Add("${tag}: review the wording of '$($Matches[0])' against the over-claim lines (S0012 2.1)")
        }

        # rule 8 anatomy and the title from the termbase
        if ($helpId -ne 'index') {
            $h1 = if ($html -match '<h1>(.*?)</h1>') { [System.Net.WebUtility]::HtmlDecode(($Matches[1] -replace '<[^>]+>', '')) } else { $null }
            if ($h1 -ne $titleOf[$tag]) { Add-Finding "title:$tag" "$tag.html title is '$h1'; the UI shows '$($titleOf[$tag])'." }
            if ($html -notmatch '<p class="lead">') { Add-Finding "anatomy-lead:$tag" "$tag.html has no 'what this is for' lead." }
            if ($html -notmatch '<img class="on-dark"[^>]*alt="[^"]+"') { Add-Finding "alt:$tag" "$tag.html has no alt text on its screenshot." }
            if ($html -notmatch '<ol class="order">') { Add-Finding "anatomy-order:$tag" "$tag.html has no 'in this order' list." }
            $orderList = [regex]::Match($html, '<ol class="order">(.*?)</ol>', 'Singleline').Groups[1].Value
            if ([regex]::Matches($orderList, '<li>').Count -gt 7) { Add-Finding "anatomy-order-length:$tag" "$tag.html has more than seven ordered steps." }
            if ($html -notmatch '<footer class="help-foot">' -or $html -notmatch 'href="index.html"') { Add-Finding "anatomy-footer:$tag" "$tag.html lacks the footer or its link to the help index." }
            $row = @($pageRows | Where-Object { $_.help -eq $helpId })[0]
            $onPage = @([regex]::Matches($html, '<details class="el" id="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
            $inMap = @($row.elements | ForEach-Object { $_.anchor })
            foreach ($a in $inMap) { if ($onPage -notcontains $a) { Add-Finding "element-missing:$tag#$a" "$tag.html has no entry for map element '$a'." } }
            foreach ($a in $onPage) { if ($inMap -notcontains $a) { Add-Finding "element-extra:$tag#$a" "$tag.html has an entry '$a' the map does not list." } }
            # CONTEXT-HELP 0.6 item R (TOURST-0097): an element whose map row names a glyph shows it before its name, and
            # only those do; the glyph is a vendored ICON-SET drawing
            foreach ($e in @($row.elements)) {
                $summary = [regex]::Match($html, '<details class="el" id="' + [regex]::Escape($e.anchor) + '">\s*<summary>(.*?)</summary>', 'Singleline').Groups[1].Value
                $glyphId = [string](Get-Prop $e 'glyph' '')
                $shows = $summary -match '<svg class="el-glyph"'
                if ($glyphId -and -not (Test-Path -LiteralPath (Join-Path $script:RepoRoot "assets\identity\glyphs\$glyphId.svg"))) { Add-Finding "glyph-file:$($row.help)#$($e.anchor)" "Map element $($e.anchor) of $($row.help) names glyph '$glyphId', which is not vendored in assets/identity/glyphs/." }
                if ($glyphId -and -not $shows) { Add-Finding "glyph-missing:$tag#$($e.anchor)" "$tag.html entry $($e.anchor) does not show the glyph $glyphId before its name (CONTEXT-HELP 0.6 item R)." }
                if (-not $glyphId -and $shows) { Add-Finding "glyph-extra:$tag#$($e.anchor)" "$tag.html entry $($e.anchor) shows a glyph its map row does not name." }
            }

            # screenshots and the capture record (rule 14, freshness)
            foreach ($theme in $script:ThemeNames) {
                if (-not (Test-Path (Join-Path $dir "img\$helpId-$theme.jpg"))) {
                    if ($SkipFreshness) { $advisories.Add("shot-missing:$tag-$theme - No screenshot $loc/img/$helpId-$theme.jpg (deferred to release capture).") }
                    else { Add-Finding "shot-missing:$tag-$theme" "No screenshot $loc/img/$helpId-$theme.jpg." }
                }
            }
            $rec = Join-Path $script:ShotsRoot "$loc\$helpId.json"
            if (-not (Test-Path $rec)) {
                if ($SkipFreshness) { $advisories.Add("capture-missing:$tag - No capture record for $tag (deferred to release capture).") }
                else { Add-Finding "capture-missing:$tag" "No capture record for $tag." }
            }
            else {
                $r = Read-Json $rec
                $recMissing = @(Get-Prop $r 'missing' @())
                foreach ($m in $recMissing) {
                    if ($SkipFreshness) { $advisories.Add("capture-missing:$tag#$m - The app does not show '$m' on $tag (recorded as absent).") }
                    else { Add-Finding "capture-missing:$tag#$m" "The app does not show '$m' on $tag (the capture recorded it as absent); fix the screen or keep the finding in the baseline." }
                }
                foreach ($e in $row.elements) {
                    if ((Get-Prop $e 'shot' $true) -ne $false -and $recMissing -notcontains $e.anchor -and $null -eq (Get-Prop (Get-Prop $r 'elements') $e.anchor)) {
                        if ($SkipFreshness) { $advisories.Add("capture-element:$tag#$($e.anchor) - The capture of $tag has no bounds for '$($e.anchor)'.") }
                        else { Add-Finding "capture-element:$tag#$($e.anchor)" "The capture of $tag has no bounds for '$($e.anchor)'; capture again." }
                    }
                }
                if (-not $SkipFreshness -and (Get-Prop $r 'layoutsSha256') -ne $layoutsNow) { Add-Finding "stale-layouts:$tag" "The layouts changed after the capture of $tag; capture again (rung 2)." }
                if (-not $SkipFreshness -and (Get-Prop $r 'stringsSha256') -ne $stringsNow[$loc]) { Add-Finding "stale-strings:$tag" "The $loc strings changed after the capture of $tag; capture again (rung 2)." }
            }
        }

        # links resolve: files, and fragments of pages
        foreach ($m in [regex]::Matches($html, '(?:href|src)="([^"]*)"')) {
            $ref = $m.Groups[1].Value
            if ($ref -match '^(https?:|mailto:)') { continue }
            $checkedLinks++
            $path, $frag = $ref -split '#', 2
            $targetFile = if ($path) { [System.IO.Path]::GetFullPath((Join-Path $dir $path)) } else { $file }
            if (-not (Test-Path -LiteralPath $targetFile)) { Add-Finding "dead-link:$tag->$ref" "$tag.html links $ref, which does not exist."; continue }
            if ($frag -and $targetFile.EndsWith('.html')) {
                $tHtml = Get-Content -LiteralPath $targetFile -Raw -Encoding utf8
                if ($tHtml -notmatch "id=`"$([regex]::Escape($frag))`"") { Add-Finding "dead-anchor:$tag->$ref" "$tag.html links $ref, and that page has no '#$frag'." }
            }
        }
    }
}
foreach ($css in @('sza-kit.css', 'help.css', 'tourist-help.css')) {
    $p = Join-Path $script:AssetHelp $css
    if (-not (Test-Path $p)) { Add-Finding "css-missing:$css" "assets/help/$css is missing."; continue }
    $c = [regex]::Replace((Get-Content -LiteralPath $p -Raw -Encoding utf8), '/\*.*?\*/', '', 'Singleline')   # comments may name what they forbid
    if ($c -match '@import|url\(\s*["'']?https?:') { Add-Finding "css-remote:$css" "$css makes a request (@import or a remote url)." }
}

# ---------------------------------------------------------------- 3b. the page names each watch screen (S0061, CONTEXT-HELP 0.4 item M)
# A watch row inherits from the phone surface of the same program; that surface's page must name the screen. Named means
# the entry the row points at carries the name the watch shows, in every shipped locale, taken from the watch's own
# strings ({wear:name} in the prose), so a renamed watch label cannot leave its help behind.
$namedWatch = 0
foreach ($row in @($watchRows | Where-Object { (Get-Prop $_ 'form') -eq 'inherit' })) {
    $res = [string](Get-Prop $row 'nameRes' ''); $anchor = [string](Get-Prop $row 'anchor' '')
    if (-not $res -or -not $anchor) { continue }
    $page = @($surfaces | Where-Object { $_.id -eq (Get-Prop $row 'parent') })[0]
    for ($depth = 0; $page -and (Get-Prop $page 'form') -eq 'inherit' -and $depth -lt 8; $depth++) {
        $page = @($surfaces | Where-Object { $_.id -eq (Get-Prop $page 'parent') })[0]
    }
    if (-not $page -or (Get-Prop $page 'form') -ne 'page') { Add-Finding "watch-no-page:$($row.id)" "Watch row $($row.id) inherits from a chain that does not end in a page."; continue }
    foreach ($loc in $locales) {
        $name = (Read-WearStrings $loc)[$res]
        $file = Join-Path (Join-Path $script:AssetHelp $loc) "$($page.help).html"
        if (-not $name -or -not (Test-Path -LiteralPath $file)) { continue }
        $html = Get-Content -LiteralPath $file -Raw -Encoding utf8
        $entry = [regex]::Match($html, '<details class="el" id="' + [regex]::Escape($anchor) + '">(.*?)</details>', 'Singleline')
        $text = if ($entry.Success) { [System.Net.WebUtility]::HtmlDecode(([regex]::Replace($entry.Groups[1].Value, '<[^>]+>', ' '))) } else { '' }
        if (-not $text.Contains($name)) { Add-Finding "watch-unnamed:$loc/$($row.id)" "$loc/$($page.help).html (entry $anchor) does not name the watch screen '$name' ($($row.id)); write {wear:$res} into it (CONTEXT-HELP 0.4 item M)." }
        else { $namedWatch++ }
    }
}

# ---------------------------------------------------------------- 4. prose sources: style and promises (every locale)
foreach ($f in Get-ChildItem -LiteralPath $script:SrcRoot -Filter '*.json') {
    $raw = Get-Content -LiteralPath $f.FullName -Raw -Encoding utf8
    try { $null = $raw | ConvertFrom-Json } catch { Add-Finding "bad-json:$($f.Name)" "$($f.Name) is not valid JSON."; continue }
    if ($f.Name -in @('capture.json')) { continue }
    $prose = [regex]::Replace($raw, '"\$comment"\s*:\s*"[^"]*"', '')
    if ($prose -match '\.\.\.|…') { Add-Finding "src-ellipsis:$($f.Name)" "$($f.Name) has '...' or the ellipsis character." }
    if ($prose -match '[—–]') { Add-Finding "src-dash:$($f.Name)" "$($f.Name) has an em or en dash." }
}
foreach ($row in $pageRows) {
    $f = Join-Path $script:SrcRoot "$($row.help).json"
    if (-not (Test-Path $f)) { Add-Finding "src-missing:$($row.help)" "No prose source docs/help/src/$($row.help).json."; continue }
    $c = Read-Json $f
    foreach ($loc in $locales) {
        $b = Get-Prop (Get-Prop $c 'locales') $loc
        if ($null -eq $b) { Add-Finding "src-locale:$($row.help)/$loc" "$($row.help).json has no '$loc' prose."; continue }
        foreach ($e in $row.elements) {
            if ($null -eq (Get-Prop (Get-Prop $b 'elements') $e.anchor)) { Add-Finding "src-element:$($row.help)/$loc#$($e.anchor)" "$($row.help).json ($loc) has no prose for '$($e.anchor)'." }
        }
    }
}

# ---------------------------------------------------------------- 5. the viewer and the code: no network, no script, no new permission
$helpSrc = Get-ChildItem -LiteralPath (Join-Path $script:PhoneMain 'java\com\sza\tourist\help') -Filter '*.kt'
$helpCode = ($helpSrc | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw -Encoding utf8 }) -join "`n"
if ($helpCode -notmatch 'javaScriptEnabled\s*=\s*false') { Add-Finding 'viewer-script' 'The help viewer does not set javaScriptEnabled = false.' }
if ($helpCode -notmatch 'blockNetworkLoads\s*=\s*true') { Add-Finding 'viewer-network' 'The help viewer does not set blockNetworkLoads = true.' }
if ($helpCode -match 'okhttp|HttpURLConnection|java\.net\.URL\b|Socket\(|retrofit') { Add-Finding 'help-network-code' 'Help code opens a connection.' }
if ($helpCode -match 'addJavascriptInterface|setWebContentsDebuggingEnabled') { Add-Finding 'viewer-bridge' 'The help viewer exposes a script bridge.' }
if ($helpCode -match 'KEYCODE_F1' -and (Get-Content (Join-Path $script:PhoneMain 'AndroidManifest.xml') -Raw) -match 'F1') { Add-Finding 'f1-global' 'F1 is mentioned in the manifest; it must never be a system-wide chord.' }

# ---------------------------------------------------------------- 5b. ported behaviour reaches its help (S0049)
# A ledger row's `docs` names the help pages that describe the behaviour it ports (PORT-LEDGER 0.1 rule 2), so a carried
# change finds its help (check-drift.ps1 prints it). The gate keeps that mapping honest from both ends: no entry may
# point at nothing, and no page may be orphaned from the ledger.
$ledgerFile = if ($Ledger) { $Ledger } else { $script:LedgerFile }
$namedPages = @{}
$mappedRows = 0
if (-not (Test-Path -LiteralPath $ledgerFile -PathType Leaf)) {
    Add-Finding 'ledger-missing' "The port ledger $ledgerFile does not exist, so no page can be tied to ported behaviour."
} else {
    $lineNo = 0
    foreach ($line in [System.IO.File]::ReadAllLines($ledgerFile)) {
        $lineNo++
        if ($line -notmatch '"docs"\s*:') { continue }
        $ledgerRow = $null
        try { $ledgerRow = $line | ConvertFrom-Json } catch { Add-Finding "ledger-bad-json:$lineNo" "Line $lineNo of the port ledger is not valid JSON."; continue }
        $dest = [string](Get-Prop $ledgerRow 'destination' "line $lineNo")
        $docsProp = $ledgerRow.PSObject.Properties['docs']
        if ($null -eq $docsProp) { continue }
        $entries = $docsProp.Value
        $mappedRows++
        if ($entries -isnot [System.Array]) { Add-Finding "docs-bad:$dest" "The ledger row of $dest has a 'docs' that is not a list."; continue }
        if ($entries.Count -eq 0) { Add-Finding "docs-bad:$dest" "The ledger row of $dest has an empty 'docs' list; name a page or remove the field."; continue }
        foreach ($entry in $entries) {
            if ($entry -isnot [string] -or [string]::IsNullOrWhiteSpace($entry)) { Add-Finding "docs-bad:$dest" "The ledger row of $dest has a 'docs' entry that is not a non-empty string."; continue }
            $text = $entry.Trim()
            if ($text.Contains('/') -or $text.Contains('\')) {
                $relative = ($text -replace '\\', '/')
                $escapes = $relative.StartsWith('/') -or ($relative -match '^[A-Za-z]:') -or (@($relative -split '/') -contains '..')
                $inHelpArea = $relative -match '^(phone/src/main/assets/help/|docs/help/src/)'
                if ($escapes -or -not $inHelpArea -or -not (Test-Path -LiteralPath (Join-Path $script:RepoRoot ($relative -replace '/', '\')) -PathType Leaf)) {
                    Add-Finding "docs-path-missing:${dest}:$relative" "The ledger row of $dest names the file '$relative' in 'docs', and it is not a help page file of this repository (an existing file under phone/src/main/assets/help/ or docs/help/src/)."
                    continue
                }
                $stem = [System.IO.Path]::GetFileNameWithoutExtension($relative)
                if ($helpIds -contains $stem) { $namedPages[$stem] = 1 + $(if ($namedPages.ContainsKey($stem)) { $namedPages[$stem] } else { 0 }) }
            }
            elseif ($helpIds -contains $text) { $namedPages[$text] = 1 + $(if ($namedPages.ContainsKey($text)) { $namedPages[$text] } else { 0 }) }
            else { Add-Finding "docs-page-unknown:${dest}:$text" "The ledger row of $dest names the help page '$text' in 'docs', and the help map has no such page." }
        }
    }
    $exempt = @{}
    $helpConfig = if (Test-Path -LiteralPath $script:HelpConfigFile) { Read-Json $script:HelpConfigFile } else { $null }
    foreach ($e in @(Get-Prop (Get-Prop $helpConfig 'portedBehaviour') 'exemptPages' @())) {
        $id = [string](Get-Prop $e 'help' '')
        if ($helpIds -notcontains $id) { Add-Finding "exempt-unknown:$id" "help.config.json exempts '$id' from the ledger mapping, and the help map has no such page." }
        if (-not (Get-Prop $e 'reason')) { Add-Finding "exempt-no-reason:$id" "help.config.json exempts '$id' from the ledger mapping and gives no reason." }
        $exempt[$id] = $true
    }
    foreach ($helpId in $helpIds) {
        if ($exempt.ContainsKey($helpId)) {
            if ($namedPages.ContainsKey($helpId)) { Add-Finding "exempt-mapped:$helpId" "help.config.json exempts '$helpId' from the ledger mapping, and $($namedPages[$helpId]) ledger row(s) now name it; remove the exemption." }
        }
        elseif (-not $namedPages.ContainsKey($helpId)) {
            Add-Finding "page-unmapped:$helpId" "No ledger row names the help page '$helpId' in 'docs': map the rows that port its behaviour (tools/port-ledger/map-docs.ps1), or exempt the page with a reason in help.config.json."
        }
    }
}

# ---------------------------------------------------------------- 6. baseline (accepted debt, may only fall)
$accepted = @()
if (Test-Path $script:BaselineFile) { $accepted = @((Read-Json $script:BaselineFile).accepted | Where-Object { $_ }) }
$fatal = @($findings | Where-Object { $accepted -notcontains $_.Key })
$baselined = @($findings | Where-Object { $accepted -contains $_.Key })
$stale = @($accepted | Where-Object { $_ -notin @($findings | ForEach-Object Key) })
foreach ($s in $stale) { $fatal += [pscustomobject]@{ Key = "stale-baseline:$s"; Text = "The baseline accepts '$s' and nothing raises it any more; remove it (the baseline only falls)." } }

# ---------------------------------------------------------------- verdict
foreach ($f in $fatal) { Write-Host "FAIL  $($f.Text)" }
foreach ($b in $baselined) { $advisories.Add("accepted in the baseline: $($b.Text)") }
foreach ($a in $advisories) { Write-Host "NOTE  $a" }
$counts = "$($surfaces.Count) surfaces ($($watchRows.Count) on the watch, $namedWatch named on a page), $($pageRows.Count) pages x $($locales.Count) locales, $checkedLinks links, $mappedRows ledger rows mapped to help, $($baselined.Count) baselined"
if ($fatal.Count -gt 0) {
    Write-Host "help-check: FAIL ($($fatal.Count) finding(s); $counts)"
    exit 1
}
if ($advisories.Count -gt 0) {
    Write-Host "help-check: PASS WITH ADVISORIES ($($advisories.Count); $counts)"
    exit 0
}
Write-Host "help-check: PASS ($counts)"
exit 0
