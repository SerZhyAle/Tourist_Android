#requires -Version 7.0
<#
.SYNOPSIS
    Shared logic of the promotion gate (S0012 P3, canon PROMOTION.md sections 1, 2 and 4): dot-sourced by assert-promotion.ps1 and
    by test-promotion-gate.ps1. Read-only; it writes nothing and reads no network.
.DESCRIPTION
    Invoke-PromotionGate -Root <repository root> returns an object with the findings (one string each, kind first), the counts
    behind the verdict line and the exit code. Finding kinds:
      BAD-LIST         the forbidden-terms list is defective (shape, a pattern that does not compile or times out, a repeated id,
                       a reason under four words, no entry of a scope, a bad scope)
      MISSING          a source or a field this gate needs is absent
      FORBIDDEN-TERM   a `published` entry matched in a published source (file:line, or file (field) for a listing)
      FORBIDDEN-FIELD  a `fields` entry matched in a discoverability field
      FORBIDDEN-BUILD  a `build` entry matched in a build file or a manifest
      LIMIT            a Play title over 30 characters, a short description over 80, a full description over 4000, an empty
                       field, or a GitHub description over 350
      TOPICS           more than 20 topics, or a topic that GitHub would refuse
      CONTACT          an e-mail address in a published source other than sza@ukr.net (SITE-FAMILY-MAP rule 3)
      AGREE            a Play title or short description of docs/POSITIONING.md that differs from the listing file, or a full
                       description that does not open with the product sentence of section 1
      POINTER          a backticked path of docs/POSITIONING.md that does not exist
#>
Set-StrictMode -Version Latest

$script:PromotionContact = 'sza@ukr.net'
$script:PromotionUtf8 = [Text.UTF8Encoding]::new($false)

function Read-PromotionText([string]$Path) { [IO.File]::ReadAllText($Path, $script:PromotionUtf8) }

# The 26 listing sources across all 13 portfolio locales: 13 phone app + 13 watch face.
function Get-PromotionListings {
    $locs = @('en', 'ar', 'bn', 'de', 'es', 'fr', 'hi', 'it', 'pt', 'ru', 'uk', 'ur', 'zh-Hans')
    $list = [Collections.Generic.List[hashtable]]::new()
    foreach ($l in $locs) {
        $pPath = if ($l -eq 'en') { 'docs/play/PLAY_LISTING.md' } else { "docs/play/PLAY_LISTING-$l.md" }
        $list.Add(@{ Id = "phone-$l"; Locale = $l; Face = $false; Path = $pPath })
    }
    foreach ($l in $locs) {
        $fPath = if ($l -eq 'en') { 'docs/play/PLAY_LISTING_WATCHFACE.md' } else { "docs/play/PLAY_LISTING_WATCHFACE-$l.md" }
        $list.Add(@{ Id = "face-$l"; Locale = $l; Face = $true; Path = $fPath })
    }
    return $list.ToArray()
}

function Get-ListingField([string]$Text, [string]$Heading) {
    $m = [regex]::Match($Text, "(?ms)^## $([regex]::Escape($Heading))[ \t]*\r?\n(.*?)(?=^## |\z)")
    if (-not $m.Success) { return $null }
    return $m.Groups[1].Value.Trim()
}

# Published sources other than the listings: the README, the positioning source, the copy deck, the help prose, the pages of
# site/ and every string table of the three modules. Relative paths with forward slashes.
function Get-PromotionPublishedPaths([string]$Root) {
    $rel = [Collections.Generic.List[string]]::new()
    foreach ($f in 'README.md', 'docs/README.md', 'docs/POSITIONING.md', 'tools/site/deck.json') {
        if (Test-Path -LiteralPath (Join-Path $Root $f) -PathType Leaf) { $rel.Add($f) }
    }
    foreach ($spec in @(@('docs/help/src', '*.json', $false), @('site', '*.html', $true))) {
        $dir = Join-Path $Root $spec[0]
        if (Test-Path -LiteralPath $dir -PathType Container) {
            foreach ($file in Get-ChildItem -LiteralPath $dir -Filter $spec[1] -File -Recurse:$spec[2] | Sort-Object FullName) {
                $rel.Add([IO.Path]::GetRelativePath($Root, $file.FullName).Replace('\', '/'))
            }
        }
    }
    foreach ($module in 'phone', 'wear', 'watchface') {
        $res = Join-Path $Root "$module/src/main/res"
        if (-not (Test-Path -LiteralPath $res -PathType Container)) { continue }
        foreach ($values in Get-ChildItem -LiteralPath $res -Directory -Filter 'values*' | Sort-Object Name) {
            foreach ($file in Get-ChildItem -LiteralPath $values.FullName -Filter 'strings*.xml' -File | Sort-Object Name) {
                $rel.Add("$module/src/main/res/$($values.Name)/$($file.Name)")
            }
        }
    }
    return , $rel
}

# Build files and manifests: where an analytics or advertising SDK would be declared.
function Get-PromotionBuildPaths([string]$Root) {
    $rel = [Collections.Generic.List[string]]::new()
    foreach ($f in 'build.gradle.kts', 'settings.gradle.kts', 'gradle/libs.versions.toml', 'phone/build.gradle.kts', 'wear/build.gradle.kts', 'watchface/build.gradle.kts') {
        if (Test-Path -LiteralPath (Join-Path $Root $f) -PathType Leaf) { $rel.Add($f) }
    }
    foreach ($module in 'phone', 'wear', 'watchface') {
        $src = Join-Path $Root "$module/src"
        if (-not (Test-Path -LiteralPath $src -PathType Container)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $src -Filter 'AndroidManifest.xml' -File -Recurse | Sort-Object FullName) {
            $rel.Add([IO.Path]::GetRelativePath($Root, $file.FullName).Replace('\', '/'))
        }
    }
    return , $rel
}

# Every file the gate reads, relative to the root (the self-test copies exactly these).
function Get-PromotionInputPaths([string]$Root) {
    $all = [Collections.Generic.List[string]]::new()
    $all.Add('tools/promotion/forbidden-terms.json')
    foreach ($l in Get-PromotionListings) { $all.Add($l.Path) }
    foreach ($p in (Get-PromotionPublishedPaths $Root)) { if (-not $all.Contains($p)) { $all.Add($p) } }
    foreach ($p in (Get-PromotionBuildPaths $Root)) { if (-not $all.Contains($p)) { $all.Add($p) } }
    return , $all
}

# The backticked repository paths (with a slash) of a text: the pointers of docs/POSITIONING.md.
function Get-PromotionPointers([string]$Text) {
    $found = [Collections.Generic.List[string]]::new()
    foreach ($m in [regex]::Matches($Text, '`([A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)+/?)`')) {
        $p = $m.Groups[1].Value
        if ($p -notmatch '^https?:' -and -not $found.Contains($p)) { $found.Add($p) }
    }
    return , $found
}

# Parses the table rows under a heading into @{ firstCellLowercase = @(other cells) }; header and separator rows are skipped.
function Get-PromotionTableRows([string]$Text, [string]$Heading) {
    $rows = [ordered]@{}
    $m = [regex]::Match($Text, "(?ms)^## $([regex]::Escape($Heading))[ \t]*\r?\n(.*?)(?=^## |\z)")
    if (-not $m.Success) { return $null }
    foreach ($line in ($m.Groups[1].Value -split "\r?\n")) {
        if ($line -notmatch '^\s*\|.*\|\s*$') { continue }
        $cells = @($line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
        if ($cells.Count -lt 2) { continue }
        if (@($cells | Where-Object { $_ -notmatch '^:?-{3,}:?$' }).Count -eq 0) { continue }
        $rows[$cells[0].ToLowerInvariant()] = @($cells | Select-Object -Skip 1)
    }
    return $rows
}

function Get-PromotionSubTableRows([string]$Text, [string]$Heading) {
    $rows = [ordered]@{}
    $m = [regex]::Match($Text, "(?ms)^### $([regex]::Escape($Heading))[ \t]*\r?\n(.*?)(?=^#{2,3} |\z)")
    if (-not $m.Success) { return $null }
    foreach ($line in ($m.Groups[1].Value -split "\r?\n")) {
        if ($line -notmatch '^\s*\|.*\|\s*$') { continue }
        $cells = @($line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
        if ($cells.Count -lt 2) { continue }
        if (@($cells | Where-Object { $_ -notmatch '^:?-{3,}:?$' }).Count -eq 0) { continue }
        $rows[$cells[0].ToLowerInvariant()] = @($cells | Select-Object -Skip 1)
    }
    return $rows
}

# The data row of the table under a heading, cells as written (the product sentence of docs/POSITIONING.md section 1); $null when absent.
function Get-PromotionDataRow([string]$Text, [string]$Heading) {
    $m = [regex]::Match($Text, "(?ms)^## $([regex]::Escape($Heading))[ \t]*\r?\n(.*?)(?=^## |\z)")
    if (-not $m.Success) { return $null }
    $rows = @(($m.Groups[1].Value -split "\r?\n") | Where-Object { $_ -match '^\s*\|.*\|\s*$' })
    if ($rows.Count -lt 3) { return $null }
    return @($rows[2].Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
}

function Get-PromotionLineNumber([string]$Text, [int]$Index) {
    $n = 1
    $pos = $Text.IndexOf("`n")
    while ($pos -ge 0 -and $pos -lt $Index) { $n++; $pos = $Text.IndexOf("`n", $pos + 1) }
    return $n
}

# The text of the sentence up to a match: from the last sentence end, list item, paragraph or blank line before it.
function Get-PromotionSentencePrefix([string]$Text, [int]$Index) {
    $start = [Math]::Max(0, $Index - 400)
    $before = $Text.Substring($start, $Index - $start)
    $cuts = [regex]::Matches($before, '[.!?](?=\s|"|<)|</?(?:li|p|h\d|ul|td|th|tr|div)(?:\s[^>]*)?>|\r?\n[ \t]*\r?\n')
    if ($cuts.Count -eq 0) { return $before }
    $last = $cuts[$cuts.Count - 1]
    return $before.Substring($last.Index + $last.Length)
}

function Find-PromotionHits([string]$Text, $Entry) {
    $hits = [Collections.Generic.List[object]]::new()
    foreach ($m in $Entry.Regex.Matches($Text)) {
        if ($m.Length -eq 0) { continue }
        if ($null -ne $Entry.Unless) {
            $prefix = Get-PromotionSentencePrefix $Text $m.Index
            if ($Entry.Unless.IsMatch($prefix)) { continue }
        }
        $hits.Add($m)
    }
    return , $hits
}

function Get-PromotionTerms([string]$Root, [System.Collections.Generic.List[string]]$Findings) {
    $path = Join-Path $Root 'tools/promotion/forbidden-terms.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $Findings.Add('MISSING tools/promotion/forbidden-terms.json'); return @() }
    try { $json = Read-PromotionText $path | ConvertFrom-Json } catch { $Findings.Add("BAD-LIST forbidden-terms.json is not valid JSON: $($_.Exception.Message)"); return @() }
    if (-not ($json.PSObject.Properties.Name -contains 'terms') -or @($json.terms).Count -eq 0) { $Findings.Add('BAD-LIST forbidden-terms.json has no terms array'); return @() }
    $entries = [Collections.Generic.List[object]]::new()
    $seen = @{}
    foreach ($t in @($json.terms)) {
        $names = $t.PSObject.Properties.Name
        $id = if ($names -contains 'id') { [string]$t.id } else { '' }
        if (-not $id) { $Findings.Add('BAD-LIST an entry has no id'); continue }
        if ($seen.ContainsKey($id)) { $Findings.Add("BAD-LIST id '$id' is repeated"); continue }
        $seen[$id] = $true
        $scope = if ($names -contains 'scope') { [string]$t.scope } else { '' }
        if ($scope -notin 'published', 'fields', 'build') { $Findings.Add("BAD-LIST '$id': scope '$scope' is not published, fields or build"); continue }
        $reason = if ($names -contains 'reason') { [string]$t.reason } else { '' }
        if (@($reason -split '\s+' | Where-Object { $_ }).Count -lt 4) { $Findings.Add("BAD-LIST '$id': the reason is under four words"); continue }
        $opts = [Text.RegularExpressions.RegexOptions]::CultureInvariant
        if (-not (($names -contains 'caseSensitive') -and $t.caseSensitive)) { $opts = $opts -bor [Text.RegularExpressions.RegexOptions]::IgnoreCase }
        $timeout = [TimeSpan]::FromSeconds(2)
        try { $rx = [regex]::new([string]$t.pattern, $opts, $timeout) } catch { $Findings.Add("BAD-LIST '$id': the pattern does not compile"); continue }
        $unless = $null
        if (($names -contains 'unless') -and $t.unless) {
            try { $unless = [regex]::new([string]$t.unless, [Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [Text.RegularExpressions.RegexOptions]::CultureInvariant, $timeout) }
            catch { $Findings.Add("BAD-LIST '$id': the unless pattern does not compile"); continue }
        }
        $entries.Add([pscustomobject]@{ Id = $id; Scope = $scope; Regex = $rx; Unless = $unless; Reason = $reason })
    }
    foreach ($scope in 'published', 'fields', 'build') {
        if (-not @($entries | Where-Object { $_.Scope -eq $scope }).Count) { $Findings.Add("BAD-LIST no entry of scope '$scope'") }
    }
    return , $entries
}

function Add-ScopedFindings([System.Collections.Generic.List[string]]$Findings, [string]$Kind, [string]$Where, [string]$Text, $Entries, [bool]$WithLines) {
    foreach ($e in $Entries) {
        try { $hits = Find-PromotionHits $Text $e } catch [System.Text.RegularExpressions.RegexMatchTimeoutException] { $Findings.Add("BAD-LIST '$($e.Id)': the pattern timed out on $Where"); continue }
        foreach ($m in $hits) {
            $where2 = if ($WithLines) { "${Where}:$(Get-PromotionLineNumber $Text $m.Index)" } else { $Where }
            $shown = $m.Value.Trim(); if ($shown.Length -gt 60) { $shown = $shown.Substring(0, 60) }
            $Findings.Add("$Kind ${where2}: '$shown' - $($e.Id): $($e.Reason)")
        }
    }
}

function Invoke-PromotionGate([string]$Root) {
    $findings = [Collections.Generic.List[string]]::new()
    $counts = [ordered]@{ Published = 0; Listings = 0; Fields = 0; Build = 0; Terms = 0 }
    $terms = Get-PromotionTerms $Root $findings
    $counts.Terms = @($terms).Count
    $published = @($terms | Where-Object { $_.Scope -eq 'published' })
    $fieldTerms = @($terms | Where-Object { $_.Scope -eq 'fields' })
    $buildTerms = @($terms | Where-Object { $_.Scope -eq 'build' })

    # 1. Published sources: forbidden terms and the one contact.
    $contactRx = [regex]'(?<![\w.%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+'
    $paths = Get-PromotionPublishedPaths $Root
    foreach ($rel in 'README.md', 'docs/POSITIONING.md', 'tools/site/deck.json') {
        if (-not $paths.Contains($rel)) { $findings.Add("MISSING $rel") }
    }
    foreach ($rel in $paths) {
        $text = Read-PromotionText (Join-Path $Root $rel)
        $scanText = if ($rel.EndsWith('.html', [StringComparison]::OrdinalIgnoreCase)) { [Net.WebUtility]::HtmlDecode($text) } else { $text }
        $counts.Published++
        Add-ScopedFindings $findings 'FORBIDDEN-TERM' $rel $scanText $published $true
        foreach ($m in $contactRx.Matches($text)) {
            if ($m.Value -ne $script:PromotionContact) { $findings.Add("CONTACT ${rel}:$(Get-PromotionLineNumber $text $m.Index): '$($m.Value)' is not the contact $($script:PromotionContact)") }
        }
    }

    # 2. The listings: the three fields of each, scanned as published text, limited, and (phone only) agreed with the positioning.
    $listings = @{}
    foreach ($l in Get-PromotionListings) {
        $full = Join-Path $Root $l.Path
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $findings.Add("MISSING $($l.Path)"); continue }
        $text = Read-PromotionText $full
        $counts.Listings++
        foreach ($m in $contactRx.Matches($text)) {
            if ($m.Value -ne $script:PromotionContact) { $findings.Add("CONTACT $($l.Path):$(Get-PromotionLineNumber $text $m.Index): '$($m.Value)' is not the contact $($script:PromotionContact)") }
        }
        $fields = @{}
        foreach ($h in 'Title', 'Short description', 'Full description') {
            $v = Get-ListingField $text $h
            if ([string]::IsNullOrWhiteSpace($v)) { $findings.Add("LIMIT $($l.Path): the $h field is missing or empty"); continue }
            $fields[$h] = $v
            Add-ScopedFindings $findings 'FORBIDDEN-TERM' "$($l.Path) ($h)" $v $published $false
        }
        $limits = @{ 'Title' = 30; 'Short description' = 80; 'Full description' = 4000 }
        foreach ($h in $limits.Keys) {
            if ($fields.ContainsKey($h) -and $fields[$h].Length -gt $limits[$h]) { $findings.Add("LIMIT $($l.Path): the $h is $($fields[$h].Length) characters, the limit is $($limits[$h])") }
        }
        foreach ($h in 'Title', 'Short description') {
            if ($fields.ContainsKey($h)) { Add-ScopedFindings $findings 'FORBIDDEN-FIELD' "$($l.Path) ($h)" $fields[$h] $fieldTerms $false; $counts.Fields++ }
        }
        $listings[$l.Id] = $fields
    }

    # 3. The positioning source: its fields, its sentence, its pointers.
    $posPath = Join-Path $Root 'docs/POSITIONING.md'
    if (Test-Path -LiteralPath $posPath -PathType Leaf) {
        $pos = Read-PromotionText $posPath
        $line = Get-PromotionDataRow $pos '1. What the product is'
        $derived = Get-PromotionTableRows $pos '3. Derived fields'
        if ($null -eq $line -or $line.Count -lt 3) { $findings.Add('MISSING docs/POSITIONING.md section "1. What the product is" (the product sentence in en, ru and uk)'); $line = $null }
        if ($null -eq $derived) { $findings.Add('MISSING docs/POSITIONING.md section "3. Derived fields"') }
        $cellOf = {
            param($rows, [string]$name, [int]$i)
            if ($null -eq $rows -or -not $rows.Contains($name) -or $rows[$name].Count -le $i) { return $null }
            return $rows[$name][$i]
        }
        $locales = @('en', 'ru', 'uk')
        for ($i = 0; $i -lt 3; $i++) {
            $loc = $locales[$i]
            $title = & $cellOf $derived 'play title' $i
            $short = & $cellOf $derived 'play short description' $i
            $phrases = & $cellOf $derived 'search phrases' $i
            foreach ($pair in @(@('play title', $title), @('play short description', $short), @('search phrases', $phrases))) {
                if ($null -eq $pair[1]) { $findings.Add("MISSING docs/POSITIONING.md derived field '$($pair[0])' ($loc)"); continue }
                Add-ScopedFindings $findings 'FORBIDDEN-FIELD' "docs/POSITIONING.md ($($pair[0]), $loc)" $pair[1] $fieldTerms $false
                $counts.Fields++
            }
            $fields = $listings["phone-$loc"]
            if ($null -ne $fields) {
                if ($null -ne $title -and $fields.ContainsKey('Title') -and $title -ne $fields['Title']) { $findings.Add("AGREE docs/POSITIONING.md Play title ($loc) '$title' differs from the listing '$($fields['Title'])'") }
                if ($null -ne $short -and $fields.ContainsKey('Short description') -and $short -ne $fields['Short description']) { $findings.Add("AGREE docs/POSITIONING.md Play short description ($loc) differs from the listing") }
                if ($null -ne $line -and $line.Count -gt $i -and $fields.ContainsKey('Full description') -and -not $fields['Full description'].StartsWith($line[$i])) {
                    $findings.Add("AGREE the Play full description ($loc) does not open with the product sentence of docs/POSITIONING.md section 1")
                }
            }
        }
        $extraSentences = Get-PromotionSubTableRows $pos '1.1 Additional Play locales'
        $extraDerived = Get-PromotionSubTableRows $pos '3.1 Additional Play locales'
        foreach ($loc in @('ar', 'bn', 'de', 'es', 'fr', 'hi', 'it', 'pt', 'ur', 'zh-Hans')) {
            $lk = $loc.ToLowerInvariant()
            $sentence = if ($null -ne $extraSentences -and $extraSentences.Contains($lk)) { $extraSentences[$lk][0] } else { $null }
            $row = if ($null -ne $extraDerived -and $extraDerived.Contains($lk) -and $extraDerived[$lk].Count -ge 3) { $extraDerived[$lk] } else { $null }
            if ([string]::IsNullOrWhiteSpace($sentence)) { $findings.Add("MISSING docs/POSITIONING.md section 1.1 product sentence ($loc)") }
            $title = if ($null -ne $row) { $row[0] } else { $null }
            $short = if ($null -ne $row) { $row[1] } else { $null }
            $phrases = if ($null -ne $row) { $row[2] } else { $null }
            foreach ($pair in @(@('play title', $title), @('play short description', $short), @('search phrases', $phrases))) {
                if ([string]::IsNullOrWhiteSpace($pair[1])) { $findings.Add("MISSING docs/POSITIONING.md section 3.1 derived field '$($pair[0])' ($loc)"); continue }
                Add-ScopedFindings $findings 'FORBIDDEN-FIELD' "docs/POSITIONING.md ($($pair[0]), $loc)" $pair[1] $fieldTerms $false
                $counts.Fields++
            }
            $fields = $listings["phone-$loc"]
            if ($null -ne $fields) {
                if ($null -ne $title -and $fields.ContainsKey('Title') -and $title -ne $fields['Title']) { $findings.Add("AGREE docs/POSITIONING.md Play title ($loc) '$title' differs from the listing '$($fields['Title'])'") }
                if ($null -ne $short -and $fields.ContainsKey('Short description') -and $short -ne $fields['Short description']) { $findings.Add("AGREE docs/POSITIONING.md Play short description ($loc) differs from the listing") }
                if (-not [string]::IsNullOrWhiteSpace($sentence) -and $fields.ContainsKey('Full description') -and -not $fields['Full description'].StartsWith($sentence)) {
                    $findings.Add("AGREE the Play full description ($loc) does not open with the product sentence of docs/POSITIONING.md section 1.1")
                }
            }
        }
        # GitHub fields.
        $ghDesc = & $cellOf $derived 'github description' 0
        $ghTopics = & $cellOf $derived 'github topics' 0
        if ($null -eq $ghDesc) { $findings.Add("MISSING docs/POSITIONING.md derived field 'GitHub description'") }
        else {
            if ($ghDesc.Length -gt 350) { $findings.Add("LIMIT docs/POSITIONING.md: the GitHub description is $($ghDesc.Length) characters, the limit is 350") }
            Add-ScopedFindings $findings 'FORBIDDEN-FIELD' 'docs/POSITIONING.md (GitHub description)' $ghDesc $fieldTerms $false; $counts.Fields++
        }
        if ($null -eq $ghTopics) { $findings.Add("MISSING docs/POSITIONING.md derived field 'GitHub topics'") }
        else {
            $topics = @($ghTopics.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            if ($topics.Count -gt 20) { $findings.Add("TOPICS $($topics.Count) topics, GitHub allows 20") }
            foreach ($t in $topics) {
                if ($t -notmatch '^[a-z0-9][a-z0-9-]{0,49}$') { $findings.Add("TOPICS '$t' is not a valid GitHub topic (lowercase letters, digits and hyphens, at most 50)") }
                Add-ScopedFindings $findings 'FORBIDDEN-FIELD' "docs/POSITIONING.md (topic '$t')" $t $fieldTerms $false
            }
            $counts.Fields++
        }
        # Pointers: every backticked path with a slash must exist.
        foreach ($p in (Get-PromotionPointers $pos)) {
            if (-not (Test-Path -LiteralPath (Join-Path $Root $p.TrimEnd('/')))) { $findings.Add("POINTER docs/POSITIONING.md: '$p' does not exist") }
        }
    }

    # 4. Build files and manifests: no analytics or advertising SDK.
    foreach ($rel in (Get-PromotionBuildPaths $Root)) {
        $text = Read-PromotionText (Join-Path $Root $rel)
        $counts.Build++
        Add-ScopedFindings $findings 'FORBIDDEN-BUILD' $rel $text $buildTerms $true
    }
    if ($counts.Build -eq 0) { $findings.Add('MISSING no build file or manifest found to scan') }

    return [pscustomobject]@{ Findings = $findings; Counts = $counts }
}
