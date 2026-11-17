# Value-table key watch - shared by check-values.ps1 and record-values.ps1 (S0071). Dot-sourced after _ledger.ps1.
#
# The ledger watches files; a value table (values/strings.xml, dimens.xml, themes.xml..) is shared with FastMediaSorter's
# other screens and differs here by design, so a file hash says nothing about it. This watch works per key instead:
#
#   watched key   a resource of a value table (string, plurals, array, dimen, color, style, integer, bool, fraction, attr,
#                 styleable) that a ported file of this product references (the destination of a ledger row: Kotlin
#                 `R.<type>.<name>`, xml `@<type>/<name>` or `?attr/<name>`), and that both the FastMediaSorter default
#                 table and this product's default table of the same module define. References inside a watched source
#                 value (a style's items, its parent, a colour that names a colour) are followed, so a dimen a watched
#                 style uses is watched too.
#   anchor        one line of docs/port-values.jsonl per watched key: module, key (`<type>:<name>`, dots of a style name
#                 written as underscores, the way R names it), source (the FastMediaSorter table that defined it),
#                 sourceSha256 (SHA-256 of the normalised source element), anchoredOn; optional carriedOn and a decision
#                 { sourceSha256, note, decidedOn } pinned to one source value, as on a ledger row.
#
# The normalised element is its outer xml without comments and without tools: attributes, whitespace runs collapsed:
# a reformatted table is no change, a changed word, placeholder, unit or item is. Only the default tables (values/ with no
# qualifier) are read on both sides: a translation or a night/size override of FastMediaSorter is not a source of this
# product (its ru and uk wording is its own), and a changed default value is the signal to read the others.
#
# This is a product process beside the PORT-LEDGER contract, not an extension of it: the contract's rows, statuses and
# check (check-drift.ps1) are unchanged, and this file is not read by any other product.

Set-StrictMode -Version Latest

$script:ValuesFile = Join-Path $script:RepoRoot 'docs\port-values.jsonl'
$script:ValueModules = [ordered]@{
    phone = @{ Source = 'app_v2/src/main/res/values'; Destination = 'phone/src/main/res/values'; Code = 'phone/src/main/' }
    wear  = @{ Source = 'wear/src/main/res/values'; Destination = 'wear/src/main/res/values'; Code = 'wear/src/main/' }
}
$script:ValueTypes = @('string', 'plurals', 'array', 'dimen', 'color', 'style', 'integer', 'bool', 'fraction', 'attr', 'styleable')
$script:ValueTypePattern = ($script:ValueTypes -join '|')
$script:ToolsNamespace = 'http://schemas.android.com/tools'

function Get-ValuesFile {
    param([string] $Values)
    if ($Values) { $Values } else { $script:ValuesFile }
}

function ConvertTo-ValueKey {
    param([Parameter(Mandatory)][string] $Type, [Parameter(Mandatory)][string] $Name)
    return "${Type}:$($Name -replace '\.', '_')"
}

function Get-ElementValueType {
    # The R type of one child element of <resources>, or $null for what carries no value (ids, eat-comment, public).
    param([Parameter(Mandatory)][System.Xml.XmlElement] $Element)
    switch ($Element.LocalName) {
        { $_ -in 'string', 'plurals', 'dimen', 'color', 'style', 'integer', 'bool', 'fraction', 'attr' } { return $_ }
        { $_ -in 'string-array', 'integer-array', 'array' } { return 'array' }
        'declare-styleable' { return 'styleable' }
        'item' {
            $type = $Element.GetAttribute('type')
            if ($type -in $script:ValueTypes -and $type -ne 'styleable') { return $type }
            return $null
        }
        default { return $null }
    }
}

function Get-NormalisedElementText {
    param([Parameter(Mandatory)][System.Xml.XmlElement] $Element)
    $copy = $Element.CloneNode($true)
    foreach ($comment in @($copy.SelectNodes('.//comment()'))) { [void]$comment.ParentNode.RemoveChild($comment) }
    foreach ($node in @($copy.SelectNodes('descendant-or-self::*'))) {
        foreach ($attribute in @($node.Attributes | Where-Object { $_.NamespaceURI -eq $script:ToolsNamespace -or $_.Name -like 'xmlns*' })) {
            [void]$node.Attributes.Remove($attribute)
        }
    }
    return (($copy.OuterXml -replace '\s+', ' ') -replace '>\s+<', '><').Trim()
}

function Get-TextSha256 {
    param([Parameter(Mandatory)][AllowEmptyString()][string] $Text)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    return ([System.Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($bytes))).ToLowerInvariant()
}

function Get-ValueReferences {
    # Every value-table key a text names: Kotlin R.<type>.<name>, xml @<type>/<name>, ?attr/<name>, a style parent.
    # A platform reference (@android:, ?android:) is not this product's table and is skipped.
    param([AllowEmptyString()][string] $Text)
    $found = [System.Collections.Generic.HashSet[string]]::new()
    if (-not $Text) { return , $found }
    foreach ($match in [regex]::Matches($Text, "(?<!android\.)\bR\.($script:ValueTypePattern)\.([A-Za-z0-9_]+)")) {
        [void]$found.Add((ConvertTo-ValueKey $match.Groups[1].Value $match.Groups[2].Value))
    }
    foreach ($match in [regex]::Matches($Text, "(?<![\w:])[@?]\+?($script:ValueTypePattern)/([A-Za-z0-9_.]+)")) {
        [void]$found.Add((ConvertTo-ValueKey $match.Groups[1].Value $match.Groups[2].Value))
    }
    foreach ($match in [regex]::Matches($Text, '\bparent="(?!@android:|android:)@?(?:style/)?([A-Za-z0-9_.]+)"')) {
        [void]$found.Add((ConvertTo-ValueKey 'style' $match.Groups[1].Value))
    }
    return , $found
}

function Read-ValueTables {
    # key -> @{ File; Element } for every value of the default tables under one directory. A key defined twice keeps
    # the first file (sorted by name); a build would refuse the duplicate anyway.
    param([Parameter(Mandatory)][string] $Root, [Parameter(Mandatory)][string] $Directory)
    $table = @{}
    $full = Join-Path $Root $Directory
    if (-not (Test-Path -LiteralPath $full -PathType Container)) { return $table }
    foreach ($file in Get-ChildItem -LiteralPath $full -Filter '*.xml' -File | Sort-Object Name) {
        $document = [System.Xml.XmlDocument]::new()
        $document.PreserveWhitespace = $false
        try { $document.Load($file.FullName) }
        catch { throw "Value table '$Directory/$($file.Name)' is not valid xml: $($_.Exception.Message)" }
        if (-not $document.DocumentElement -or $document.DocumentElement.LocalName -ne 'resources') { continue }
        $relative = "$Directory/$($file.Name)"
        foreach ($element in $document.DocumentElement.ChildNodes) {
            if ($element -isnot [System.Xml.XmlElement]) { continue }
            $type = Get-ElementValueType $element
            $name = $element.GetAttribute('name')
            if (-not $type -or -not $name) { continue }
            $key = ConvertTo-ValueKey $type $name
            if (-not $table.ContainsKey($key)) { $table[$key] = @{ File = $relative; Element = $element } }
            if ($type -eq 'styleable') {
                foreach ($child in $element.ChildNodes) {
                    if ($child -is [System.Xml.XmlElement] -and $child.LocalName -eq 'attr' -and $child.GetAttribute('name')) {
                        $attrKey = ConvertTo-ValueKey 'attr' $child.GetAttribute('name')
                        if (-not $table.ContainsKey($attrKey)) { $table[$attrKey] = @{ File = $relative; Element = $child } }
                    }
                }
            }
        }
    }
    return $table
}

function Resolve-StyleableKey {
    # R.styleable.Foo_bar names the attribute bar of declare-styleable Foo: the longest declared prefix wins.
    param([Parameter(Mandatory)][string] $Key, [Parameter(Mandatory)][hashtable] $Table)
    if ($Table.ContainsKey($Key) -or -not $Key.StartsWith('styleable:')) { return $Key }
    $name = $Key.Substring('styleable:'.Length)
    $parts = $name -split '_'
    for ($count = $parts.Count - 1; $count -ge 1; $count--) {
        $candidate = 'styleable:' + ($parts[0..($count - 1)] -join '_')
        if ($Table.ContainsKey($candidate)) { return $candidate }
    }
    return $Key
}

function Test-SourceDefinesKey {
    # Does the FastMediaSorter table define this product's key, under its own name or its source spelling?
    param([Parameter(Mandatory)][string] $Key, [Parameter(Mandatory)][hashtable] $SourceTable)
    return ($SourceTable.ContainsKey($Key) -or $SourceTable.ContainsKey(($Key -creplace 'Tourist', 'FastMediaSorter')))
}

function Get-WatchedValueKeys {
    # For one module: key -> @{ File; Sha256 } of every watched key (see the header), from the ledger's destinations.
    param(
        [Parameter(Mandatory)][string] $Module,
        [Parameter(Mandatory)][string] $SourceRoot,
        [Parameter(Mandatory)][string] $DestinationRoot,
        [Parameter(Mandatory)] $LedgerRows
    )
    $map = $script:ValueModules[$Module]
    $sourceTable = Read-ValueTables -Root $SourceRoot -Directory $map.Source
    $destinationTable = Read-ValueTables -Root $DestinationRoot -Directory $map.Destination
    $pending = [System.Collections.Generic.Queue[string]]::new()
    foreach ($row in $LedgerRows) {
        $destination = [string]$row['destination']
        if (-not $destination.StartsWith($map.Code) -or $destination.StartsWith("$($map.Destination)/")) { continue }
        if ([IO.Path]::GetExtension($destination) -notin '.kt', '.xml') { continue }
        $file = Join-Path $DestinationRoot $destination
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { continue }
        foreach ($key in (Get-ValueReferences ([System.IO.File]::ReadAllText($file)))) { $pending.Enqueue($key) }
    }
    $watched = [ordered]@{}
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    while ($pending.Count) {
        # Keys are this product's names. The port renamed FastMediaSorter to Tourist inside names (Widget.Tourist.Button
        # is Widget.FastMediaSorter.Button there), so a name the source lacks is looked up under its source spelling,
        # and the names a source value references are read back in this product's spelling.
        $key = Resolve-StyleableKey -Key $pending.Dequeue() -Table $destinationTable
        if (-not $seen.Add($key)) { continue }
        if (-not $destinationTable.ContainsKey($key)) { continue }
        $sourceKey = $key
        if (-not $sourceTable.ContainsKey($sourceKey)) { $sourceKey = $key -creplace 'Tourist', 'FastMediaSorter' }
        if (-not $sourceTable.ContainsKey($sourceKey)) { continue }
        $entry = $sourceTable[$sourceKey]
        $text = Get-NormalisedElementText $entry.Element
        $watched[$key] = @{ File = $entry.File; Sha256 = (Get-TextSha256 $text) }
        foreach ($inner in (Get-ValueReferences $entry.Element.OuterXml)) { $pending.Enqueue(($inner -creplace 'FastMediaSorter', 'Tourist')) }
        if ($key.StartsWith('style:') -and $entry.Element.GetAttribute('name') -match '^(.+)\.[^.]+$' -and -not $entry.Element.HasAttribute('parent')) {
            $pending.Enqueue((ConvertTo-ValueKey 'style' ($Matches[1] -creplace 'FastMediaSorter', 'Tourist')))
        }
    }
    return [pscustomobject]@{ Watched = $watched; SourceTable = $sourceTable; Referenced = $seen }
}

function Get-ValueAnchors {
    # module|key -> row. A missing file is an empty watch: nothing anchored yet.
    param([Parameter(Mandatory)][string] $Path)
    $anchors = [ordered]@{}
    if (-not (Test-Path -LiteralPath $Path)) { return $anchors }
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $row = $null
        try { $row = $line | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
        catch { throw "$Path line ${lineNumber} is not valid JSON: $($_.Exception.Message)" }
        foreach ($field in 'module', 'key', 'source', 'sourceSha256', 'anchoredOn') {
            if (-not $row.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$row[$field])) { throw "$Path line ${lineNumber} has no '$field'." }
        }
        if (-not $script:ValueModules.Contains([string]$row['module'])) { throw "$Path line ${lineNumber}: unknown module '$($row['module'])'." }
        if ($row['sourceSha256'] -notmatch '^[0-9a-f]{64}$') { throw "$Path line ${lineNumber}: sourceSha256 is not a lower-case hex SHA-256." }
        $id = "$($row['module'])|$($row['key'])"
        if ($anchors.Contains($id)) { throw "$Path line ${lineNumber}: $id is anchored twice." }
        $anchors[$id] = $row
    }
    return $anchors
}

function Save-ValueAnchors {
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)] $Anchors)
    $lines = foreach ($id in ($Anchors.Keys | Sort-Object { [string]$_ } -Culture ([cultureinfo]::InvariantCulture))) {
        $row = $Anchors[$id]
        $ordered = [ordered]@{}
        foreach ($field in 'module', 'key', 'source', 'sourceSha256', 'anchoredOn', 'carriedOn', 'decision') {
            if ($row.ContainsKey($field)) { $ordered[$field] = $row[$field] }
        }
        foreach ($field in $row.Keys) { if (-not $ordered.Contains($field)) { $ordered[$field] = $row[$field] } }
        $ordered | ConvertTo-Json -Compress -Depth 5
    }
    Write-JsonLinesFile -Path $Path -Lines @($lines)
}

function Get-HelpCitations {
    # name -> help prose files that cite {ui:name} or {wear:name} (CLAUDE.md section 2 rule 7): a changed string is
    # also a help text to read.
    param([Parameter(Mandatory)][string] $DestinationRoot)
    $citations = @{}
    $prose = Join-Path $DestinationRoot 'docs\help\src'
    if (-not (Test-Path -LiteralPath $prose -PathType Container)) { return $citations }
    foreach ($file in Get-ChildItem -LiteralPath $prose -Filter '*.json' -File) {
        foreach ($match in [regex]::Matches([System.IO.File]::ReadAllText($file.FullName), '\{(?:ui|wear):([A-Za-z0-9_]+)\}')) {
            $name = $match.Groups[1].Value
            if (-not $citations.ContainsKey($name)) { $citations[$name] = [System.Collections.Generic.SortedSet[string]]::new() }
            [void]$citations[$name].Add("docs/help/src/$($file.Name)")
        }
    }
    return $citations
}
