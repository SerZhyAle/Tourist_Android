# Port ledger core - shared by every script of tools/port-ledger (S0002, handoff section 6a item 2).
# Dot-sourced, never run directly.
#
# docs/port-ledger.jsonl is one JSON object per line, one line per ported file. Mandatory fields:
#   source        FastMediaSorter path, repo-relative, forward slashes
#   sourceSha256  SHA-256 (lower-case hex) of the source bytes at port time or last carry
#   destination   this repository's path, repo-relative, forward slashes
#   portedOn      yyyy-MM-dd
# Optional fields:
#   destinationSha256  SHA-256 of the destination at port time or last carry
#   carriedOn     yyyy-MM-dd, set when a newer FastMediaSorter version was carried across
#   decision      { sourceSha256, note, decidedOn } - a deliberate decision NOT to carry, pinned to the
#                 source version it was made about; the next source change is drift again
#
#   docs          list of help pages that describe the row's behaviour, by name (the `help` id of a page of
#                 help-map.json) or by repo-relative path (PORT-LEDGER 0.1 rule 2). Read since S0049: the drift
#                 report prints it for every uncarried row and tools/help/check-help.ps1 checks it.
#
#   kind          full (the default) or partial (PORT-LEDGER 0.1 rule 6, S0052): the destination holds only a part of the
#                 source file. A partial row needs `region`, the text that names the ported part; a later change to
#                 the source is drift as for any row, and the report says that only part of the file is carried.
#   region        for a partial row, what is ported (a class, a function, a field, a set of routes)
#
# docs/port-scope.json (PORT-LEDGER 0.1 rule 5, S0052) is the third file of the family: the scope of the
# FastMediaSorter source the kit draws from. `include` lists globs over source paths, `exclude` lists
# { glob, reason } objects (a reason is required); a source file inside `include` that has no ledger row and no
# exclusion is NEW SOURCE. An exclusion of one exact path may carry `sourceSha256` + `decidedOn` (written by
# exclude-source.ps1 -Pin, never typed): it then covers that file version only, and the next change is NEW SOURCE
# again. An exclusion may carry `ticket` (the port ticket of a known gap), which only counts it as a gap.
#
# Two more files belong to the family:
#   docs/port-history-baseline.jsonl   the closest committed snapshot of each destination (provenance of
#                 the baseline of rows ported before destinationSha256 existed); written once, read-only
#   docs/local-divergence.jsonl        one classification per local edit: id (LDnnnn), destination,
#                 destinationSha256 (the content the decision was made about), class (local-by-design |
#                 carry-back), note, ticket, decidedOn, and for carry-back a request { pack, state
#                 (open|applied|declined), openedOn, resolvedOn, evidence }
#
# Invariants the whole tool keeps: the hash is always computed, never typed; a path never escapes its
# repository root; the ledger is written atomically as UTF-8 without BOM with LF endings, sorted by
# (source, destination) so a carry shows up as a one-line diff.

Set-StrictMode -Version Latest

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:LedgerFile = Join-Path $script:RepoRoot 'docs\port-ledger.jsonl'
$script:FmsRoot = 'P:\ANDROID\FastMediaSorter_mob_v2'
$script:RequiredFields = @('source', 'sourceSha256', 'destination', 'portedOn')
$script:DivergenceFile = Join-Path $script:RepoRoot 'docs\local-divergence.jsonl'
$script:HistoryFile = Join-Path $script:RepoRoot 'docs\port-history-baseline.jsonl'
$script:DivergenceRequiredFields = @('id', 'destination', 'destinationSha256', 'class', 'note', 'decidedOn')
$script:DivergenceClasses = @('local-by-design', 'carry-back')
$script:RequestStates = @('open', 'applied', 'declined')
$script:PackPattern = '^PLAN/[^/]+/requests/fms-[a-z0-9][a-z0-9-]*\.md$'

function Get-SourceRoot {
    # Explicit argument first, then the machine override, then the default on this workstation.
    param([string] $SourceRoot)
    $candidate = if ($SourceRoot) { $SourceRoot } elseif ($env:TOURIST_FMS_ROOT) { $env:TOURIST_FMS_ROOT } else { $script:FmsRoot }
    if (-not (Test-Path -LiteralPath $candidate -PathType Container)) {
        throw "FastMediaSorter root '$candidate' not found. Pass -SourceRoot or set TOURIST_FMS_ROOT."
    }
    return (Resolve-Path -LiteralPath $candidate).Path
}

function Get-DestinationRoot {
    param([string] $DestinationRoot)
    if (-not $DestinationRoot) { return $script:RepoRoot }
    if (-not (Test-Path -LiteralPath $DestinationRoot -PathType Container)) {
        throw "Destination root '$DestinationRoot' not found."
    }
    return (Resolve-Path -LiteralPath $DestinationRoot).Path
}

function Get-LedgerFile {
    param([string] $Ledger)
    if ($Ledger) { $Ledger } else { $script:LedgerFile }
}

function ConvertTo-RelativeLedgerPath {
    # Backslashes become forward slashes, './' goes away, and anything absolute or climbing out ('..')
    # is refused: a ledger row may only relate two files inside their own trees.
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)][string] $Role)
    $normalized = (($Path -replace '\\', '/').Trim()) -replace '^\./', ''
    $segments = @($normalized -split '/')
    $escapesRoot = ($normalized -eq '') -or $normalized.StartsWith('/') -or
        ($normalized -match '^[A-Za-z]:') -or ($segments -contains '..')
    if ($escapesRoot) {
        throw "$Role path '$Path' must be a relative path that stays inside its repository."
    }
    return $normalized
}

function Get-FileSha256 {
    param([Parameter(Mandatory)][string] $Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-FileSha256Variants {
    # The hashes one destination file may legitimately be recorded under: its raw bytes, and - for a text
    # file with CRLF line endings - its bytes with CRLF folded to LF. A git blob is stored with LF
    # (.gitattributes eol=lf) while a Windows working copy may carry CRLF, so a hash taken from history
    # and a hash taken from disk differ for a file nobody edited. A line-ending-only difference is not
    # a local edit. A file with a NUL byte in its first 8000 bytes is binary and is never folded.
    param([Parameter(Mandatory)][string] $Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $sha = [System.Security.Cryptography.SHA256]
    $variants = [System.Collections.Generic.List[string]]::new()
    $variants.Add([System.BitConverter]::ToString($sha::HashData($bytes)).Replace('-', '').ToLowerInvariant())
    $probe = [Math]::Min($bytes.Length, 8000)
    $binary = $false
    for ($i = 0; $i -lt $probe; $i++) { if ($bytes[$i] -eq 0) { $binary = $true; break } }
    if (-not $binary) {
        $folded = [System.IO.MemoryStream]::new($bytes.Length)
        for ($i = 0; $i -lt $bytes.Length; $i++) {
            if ($bytes[$i] -eq 13 -and ($i + 1) -lt $bytes.Length -and $bytes[$i + 1] -eq 10) { continue }
            $folded.WriteByte($bytes[$i])
        }
        if ($folded.Length -ne $bytes.Length) {
            $variants.Add([System.BitConverter]::ToString($sha::HashData($folded.ToArray())).Replace('-', '').ToLowerInvariant())
        }
    }
    return , @($variants)
}

function Test-FileMatchesSha256 {
    # True when the file hashes to the recorded value in any of the variants of Get-FileSha256Variants.
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)][string] $Recorded)
    return ($Recorded -in (Get-FileSha256Variants $Path))
}

function Get-SourceChangeDate {
    # The date the current version of a FastMediaSorter source appeared (S0044, the age the lag budget counts from):
    #   - a clean file in a git checkout: the date of the last commit that touched it;
    #   - a file with an edit that is not committed, or any file when the root is no git checkout: its last-write date;
    #   - a removed file: the date of the last commit that touched it (an uncommitted removal has no date of its own).
    # $null when no date can be found. A caller treats $null as past any budget, never as young.
    param([Parameter(Mandatory)][string] $SourceRoot, [Parameter(Mandatory)][string] $Source)
    $file = Join-Path $SourceRoot $Source
    $exists = Test-Path -LiteralPath $file -PathType Leaf
    $hasGit = (Test-Path -LiteralPath (Join-Path $SourceRoot '.git')) -and [bool](Get-Command git -ErrorAction SilentlyContinue)
    if ($hasGit) {
        $dirty = $exists -and [bool](git -C $SourceRoot status --porcelain --untracked-files=no -- $Source 2>$null)
        if (-not $dirty) {
            $stamp = "$(git -C $SourceRoot log -1 --format=%cs -- $Source 2>$null)".Trim()
            if ($stamp -match '^\d{4}-\d{2}-\d{2}$') { return [datetime]::ParseExact($stamp, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture) }
        }
    }
    if ($exists) { return (Get-Item -LiteralPath $file).LastWriteTime.Date }
    return $null
}

function Get-LedgerRows {
    # A missing or empty ledger is a valid, empty ledger: nothing has been ported yet.
    param([Parameter(Mandatory)][string] $Path)
    $rows = [System.Collections.Generic.List[hashtable]]::new()
    if (-not (Test-Path -LiteralPath $Path)) { return , $rows }
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $row = $null
        try { $row = $line | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
        catch { throw "$Path line ${lineNumber} is not valid JSON: $($_.Exception.Message)" }
        foreach ($field in $script:RequiredFields) {
            if (-not $row.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$row[$field])) {
                throw "$Path line ${lineNumber} has no '$field'."
            }
        }
        if ($row['sourceSha256'] -notmatch '^[0-9a-f]{64}$') {
            throw "$Path line ${lineNumber}: sourceSha256 is not a lower-case hex SHA-256."
        }
        if ($row.ContainsKey('destinationSha256') -and $row['destinationSha256'] -notmatch '^[0-9a-f]{64}$') {
            throw "$Path line ${lineNumber}: destinationSha256 is not a lower-case hex SHA-256."
        }
        $null = ConvertTo-RelativeLedgerPath $row['source'] 'Source'
        $null = ConvertTo-RelativeLedgerPath $row['destination'] 'Destination'
        if ($row.ContainsKey('docs')) { $null = Assert-DocsList $row['docs'] "$Path line ${lineNumber}" }
        $null = Assert-RowKind $row "$Path line ${lineNumber}"
        $rows.Add($row)
    }
    # The leading comma keeps the list whole on the way out: a bare return enumerates it in the
    # pipeline, and an empty ledger would arrive at the caller as $null.
    return , $rows
}

function Assert-RowKind {
    # `kind` is full or partial (PORT-LEDGER 0.1 rule 2); a partial row names the ported part in `region` (rule 6),
    # and a region on a full row is a contradiction. Returns the kind ('full' when the row has none).
    param([Parameter(Mandatory)] $Row, [Parameter(Mandatory)][string] $Where)
    $kind = if ($Row.ContainsKey('kind')) { [string]$Row['kind'] } else { 'full' }
    if ($kind -notin 'full', 'partial') { throw "$Where : kind '$kind' is not full or partial." }
    $hasRegion = $Row.ContainsKey('region') -and -not [string]::IsNullOrWhiteSpace([string]$Row['region'])
    if ($kind -eq 'partial' -and -not $hasRegion) { throw "$Where : a partial row needs a 'region' that names the ported part." }
    if ($kind -eq 'full' -and $Row.ContainsKey('region')) { throw "$Where : a full row has no 'region' (set kind to partial)." }
    return $kind
}

function Get-RowKind {
    param([Parameter(Mandatory)] $Row)
    if ($Row.ContainsKey('kind')) { [string]$Row['kind'] } else { 'full' }
}

function Assert-DocsList {
    # The `docs` field is a list of non-empty, duplicate-free strings: a help page name, or a repo-relative path
    # that stays inside the repository. Returns the entries as a string array. Whether a name is a page of the help
    # map is the help gate's question (tools/help/check-help.ps1); this only keeps the field readable.
    param($Value, [Parameter(Mandatory)][string] $Where)
    if ($Value -isnot [System.Collections.IList] -or $Value -is [string]) { throw "$Where : 'docs' is not a list." }
    $entries = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in $Value) {
        if ($entry -isnot [string] -or [string]::IsNullOrWhiteSpace($entry)) { throw "$Where : 'docs' holds an entry that is not a non-empty string." }
        $text = $entry.Trim()
        if ($text.Contains('/') -or $text.Contains('\')) { $text = ConvertTo-RelativeLedgerPath $text 'Docs' }
        elseif ($text -notmatch '^[a-z0-9][a-z0-9.-]*$') { throw "$Where : 'docs' entry '$entry' is neither a help page name nor a path." }
        if ($entries.Contains($text)) { throw "$Where : 'docs' names '$text' twice." }
        $entries.Add($text)
    }
    return , @($entries)
}

function Get-RowDocs {
    # The docs entries of a ledger row as a string array; empty when the row maps no help page.
    param([Parameter(Mandatory)] $Row)
    # Call it by assignment, never inside @(): the leading comma keeps an empty list whole, and @() would wrap it again.
    if (-not $Row.ContainsKey('docs')) { return , @() }
    $entries = Assert-DocsList $Row['docs'] 'docs'
    return , $entries
}

function Get-ShippedLocaleNames {
    # The UI's locale set at a root: the source locale plus every values-xx / values-b+xx+Script directory with a strings file.
    param([Parameter(Mandatory)][string] $Root)
    $extra = [System.Collections.Generic.List[string]]::new()
    $res = Join-Path $Root 'phone\src\main\res'
    if (Test-Path -LiteralPath $res -PathType Container) {
        foreach ($directory in Get-ChildItem -LiteralPath $res -Directory -Filter 'values-*') {
            if (-not (Test-Path -LiteralPath (Join-Path $directory.FullName 'strings.xml'))) { continue }
            if ($directory.Name -match '^values-([a-z]{2,3})$') {
                $extra.Add($Matches[1])
            } elseif ($directory.Name -match '^values-b\+([a-z]{2,3})\+([A-Za-z0-9]+)$') {
                $extra.Add("$($Matches[1])-$($Matches[2])")
            }
        }
    }
    return , (@('en') + @($extra | Sort-Object))
}

function Get-AffectedHelp {
    # What carrying a row obliges on the documentation side (S0049): for each `docs` entry, the prose source and the
    # strings the page names. A name entry reads docs/help/src/<name>.json and collects its {ui:string_name} marks; a path
    # entry is reported as it is. Never fails on a missing file: the help gate is the one that fails a bad mapping.
    param([Parameter(Mandatory)] $Row, [Parameter(Mandatory)][string] $Root)
    $result = [System.Collections.Generic.List[object]]::new()
    foreach ($entry in (Get-RowDocs $Row)) {
        $isName = -not ($entry.Contains('/'))
        $prose = if ($isName) { "docs/help/src/$entry.json" } else { $entry }
        $proseFile = Join-Path $Root ($prose -replace '/', '\')
        $strings = @()
        if ($isName -and (Test-Path -LiteralPath $proseFile -PathType Leaf)) {
            $raw = [System.IO.File]::ReadAllText($proseFile, [System.Text.Encoding]::UTF8)
            $strings = @([regex]::Matches($raw, '\{ui:([A-Za-z0-9_]+)\}') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        }
        $result.Add([pscustomobject]@{ Entry = $entry; Prose = $prose; Strings = $strings })
    }
    return , @($result)
}

function Save-LedgerRows {
    # Field order in every row is fixed, rows sort by (source, destination), the write goes through a
    # temp file, and the encoding is UTF-8 without BOM with LF endings - a commit then carries the same
    # bytes on every machine.
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)] $Rows)
    $fieldOrder = @('source', 'sourceSha256', 'destination', 'destinationSha256', 'portedOn', 'carriedOn', 'decision')
    $orderedRows = @($Rows) | Sort-Object -Property { $_['source'] }, { $_['destination'] }
    $lines = foreach ($row in $orderedRows) {
        $ordered = [ordered]@{}
        foreach ($field in $fieldOrder) { if ($row.ContainsKey($field)) { $ordered[$field] = $row[$field] } }
        # PORT-LEDGER readers ignore unknown fields, but writers must not erase them.
        foreach ($field in @($row.Keys | Where-Object { $_ -notin $fieldOrder } | Sort-Object)) {
            $ordered[$field] = $row[$field]
        }
        $ordered | ConvertTo-Json -Compress -Depth 100 -EscapeHandling Default
    }
    Write-JsonLinesFile $Path $(if ($lines) { @($lines) } else { @() })
}

function Write-JsonLinesFile {
    # One atomic write for every file of this folder: temp file, UTF-8 without BOM, LF endings.
    param([Parameter(Mandatory)][string] $Path, [string[]] $Lines)
    $content = if ($Lines) { ($Lines -join "`n") + "`n" } else { '' }
    $directory = Split-Path -Parent $Path
    if ($directory -and -not (Test-Path -LiteralPath $directory)) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }
    $staging = "$Path.writetmp"
    [System.IO.File]::WriteAllText($staging, $content, [System.Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $staging -Destination $Path -Force
}

function Find-Rows {
    # Rows whose source matches, optionally narrowed to one destination (one source may port to several
    # places). The leading comma keeps the result one array - without it a zero- or one-hit result
    # unwraps on return, and the caller's .Count then counts hashtable keys instead of rows.
    param([Parameter(Mandatory)] $Rows, [Parameter(Mandatory)][string] $Source, [string] $Destination)
    return , @($Rows | Where-Object {
        $_['source'] -eq $Source -and (-not $Destination -or $_['destination'] -eq $Destination)
    })
}

function Get-DivergenceFile {
    param([string] $Divergence)
    if ($Divergence) { $Divergence } else { $script:DivergenceFile }
}

function Get-HistoryFile {
    param([string] $History)
    if ($History) { $History } else { $script:HistoryFile }
}

function Assert-Date {
    param([Parameter(Mandatory)][string] $Value, [Parameter(Mandatory)][string] $Where)
    if ($Value -notmatch '^\d{4}-\d{2}-\d{2}$') { throw "$Where is not yyyy-MM-dd." }
}

function Get-DivergenceRows {
    # The local-divergence ledger (docs/local-divergence.jsonl), one classification per line. A missing
    # file is an empty ledger. Every field is checked here so a hand edit cannot smuggle in a state the
    # report would misread: a carry-back row always has a request, a resolved request always has evidence.
    param([Parameter(Mandatory)][string] $Path)
    $rows = [System.Collections.Generic.List[hashtable]]::new()
    if (-not (Test-Path -LiteralPath $Path)) { return , $rows }
    $seen = @{}
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $where = "$Path line $lineNumber"
        $row = $null
        try { $row = $line | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
        catch { throw "$where is not valid JSON: $($_.Exception.Message)" }
        foreach ($field in $script:DivergenceRequiredFields) {
            if (-not $row.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$row[$field])) { throw "$where has no '$field'." }
        }
        if ($row['id'] -notmatch '^LD\d{4}$') { throw "$where : id '$($row['id'])' is not LDnnnn." }
        if ($seen.ContainsKey($row['id'])) { throw "$where : id $($row['id']) is used twice." }
        $seen[$row['id']] = $true
        $null = ConvertTo-RelativeLedgerPath $row['destination'] 'Destination'
        if ($row['destinationSha256'] -notmatch '^[0-9a-f]{64}$') { throw "$where : destinationSha256 is not a lower-case hex SHA-256." }
        if ($row['class'] -notin $script:DivergenceClasses) { throw "$where : class '$($row['class'])' is not one of: $($script:DivergenceClasses -join ', ')." }
        Assert-Date ([string]$row['decidedOn']) "$where : decidedOn"
        if ($row['class'] -eq 'local-by-design') {
            if ($row.ContainsKey('request')) { throw "$where : a local-by-design row has no request." }
            $rows.Add($row)
            continue
        }
        if (-not $row.ContainsKey('request') -or $row['request'] -isnot [System.Collections.IDictionary]) { throw "$where : a carry-back row needs a request." }
        $request = $row['request']
        foreach ($field in @('pack', 'state', 'openedOn')) {
            if (-not $request.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$request[$field])) { throw "$where : request has no '$field'." }
        }
        if ($request['pack'] -notmatch $script:PackPattern) { throw "$where : request pack '$($request['pack'])' is not PLAN/<ticket>/requests/fms-<topic>.md." }
        if ($request['state'] -notin $script:RequestStates) { throw "$where : request state '$($request['state'])' is not one of: $($script:RequestStates -join ', ')." }
        Assert-Date ([string]$request['openedOn']) "$where : request openedOn"
        if ($request['state'] -eq 'open') {
            if ($request.ContainsKey('resolvedOn') -or $request.ContainsKey('evidence')) { throw "$where : an open request has no resolvedOn or evidence." }
        }
        else {
            foreach ($field in @('resolvedOn', 'evidence')) {
                if (-not $request.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$request[$field])) { throw "$where : a $($request['state']) request needs '$field'." }
            }
            Assert-Date ([string]$request['resolvedOn']) "$where : request resolvedOn"
        }
        $rows.Add($row)
    }
    return , $rows
}

function Save-DivergenceRows {
    # Fixed field order, rows sorted by id, unknown fields kept - the same discipline as the port ledger.
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)] $Rows)
    $order = @('id', 'destination', 'destinationSha256', 'class', 'note', 'ticket', 'decidedOn', 'request')
    $requestOrder = @('pack', 'state', 'openedOn', 'resolvedOn', 'evidence')
    $lines = foreach ($row in (@($Rows) | Sort-Object -Property { $_['id'] })) {
        $ordered = [ordered]@{}
        foreach ($field in $order) {
            if (-not $row.ContainsKey($field)) { continue }
            if ($field -eq 'request') {
                $request = $row['request']
                $orderedRequest = [ordered]@{}
                foreach ($key in $requestOrder) { if ($request.ContainsKey($key)) { $orderedRequest[$key] = $request[$key] } }
                foreach ($key in @($request.Keys | Where-Object { $_ -notin $requestOrder } | Sort-Object)) { $orderedRequest[$key] = $request[$key] }
                $ordered['request'] = $orderedRequest
            }
            else { $ordered[$field] = $row[$field] }
        }
        foreach ($field in @($row.Keys | Where-Object { $_ -notin $order } | Sort-Object)) { $ordered[$field] = $row[$field] }
        $ordered | ConvertTo-Json -Compress -Depth 100 -EscapeHandling Default
    }
    Write-JsonLinesFile $Path $(if ($lines) { @($lines) } else { @() })
}

function Get-HistoryBaseline {
    # docs/port-history-baseline.jsonl: the closest committed snapshot of each destination, one per
    # destination, written once by baseline-history.py. A missing file is an empty baseline.
    param([Parameter(Mandatory)][string] $Path)
    $snapshots = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $snapshots }
    $lineNumber = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $snapshot = $null
        try { $snapshot = $line | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
        catch { throw "$Path line ${lineNumber} is not valid JSON: $($_.Exception.Message)" }
        foreach ($field in @('destination', 'anchorOn', 'snapshotOn', 'destinationSha256')) {
            if (-not $snapshot.ContainsKey($field) -or [string]::IsNullOrWhiteSpace([string]$snapshot[$field])) { throw "$Path line ${lineNumber} has no '$field'." }
        }
        if ($snapshot['destinationSha256'] -notmatch '^[0-9a-f]{64}$') { throw "$Path line ${lineNumber}: destinationSha256 is not a lower-case hex SHA-256." }
        if ($snapshots.ContainsKey($snapshot['destination'])) { throw "$Path line ${lineNumber}: destination '$($snapshot['destination'])' appears twice." }
        $snapshots[$snapshot['destination']] = $snapshot
    }
    return $snapshots
}

# ---------------------------------------------------------------------------------------------------------
# The scope file (docs/port-scope.json, PORT-LEDGER 0.1 rule 5, S0052): what in FastMediaSorter the kit draws from.
# ---------------------------------------------------------------------------------------------------------

function Get-ScopeFile {
    # Explicit argument first; otherwise the scope file sits beside its ledger (docs/port-scope.json next to
    # docs/port-ledger.jsonl), so a check pointed at a throw-away ledger never reads this repository's scope.
    param([string] $Scope, [Parameter(Mandatory)][string] $LedgerPath)
    if ($Scope) { return $Scope }
    return (Join-Path (Split-Path -Parent $LedgerPath) 'port-scope.json')
}

function ConvertTo-GlobRegex {
    # Scope globs: `*` any run of characters but `/`, `?` one character but `/`, `**/` any number of directories
    # (including none), `**` anything including `/`. Everything else is literal. Anchored at both ends.
    param([Parameter(Mandatory)][string] $Glob)
    $builder = [System.Text.StringBuilder]::new('^')
    $i = 0
    while ($i -lt $Glob.Length) {
        $c = $Glob[$i]
        if ($c -eq '*') {
            if (($i + 1) -lt $Glob.Length -and $Glob[$i + 1] -eq '*') {
                if (($i + 2) -lt $Glob.Length -and $Glob[$i + 2] -eq '/') { [void]$builder.Append('(?:.*/)?'); $i += 3 }
                else { [void]$builder.Append('.*'); $i += 2 }
            }
            else { [void]$builder.Append('[^/]*'); $i++ }
        }
        elseif ($c -eq '?') { [void]$builder.Append('[^/]'); $i++ }
        else { [void]$builder.Append([regex]::Escape([string]$c)); $i++ }
    }
    [void]$builder.Append('$')
    return $builder.ToString()
}

function Assert-ScopeGlob {
    # A scope glob is a relative path with forward slashes whose first segment is literal: the literal leading
    # directories bound the walk of the source tree, so no glob can ask for a scan of the whole repository.
    param([Parameter(Mandatory)][string] $Glob, [Parameter(Mandatory)][string] $Where)
    if ([string]::IsNullOrWhiteSpace($Glob)) { throw "$Where : an empty glob." }
    if ($Glob.Contains('\')) { throw "$Where : glob '$Glob' uses a backslash; paths use forward slashes." }
    $null = ConvertTo-RelativeLedgerPath $Glob "Scope glob ($Where)"
    $first = @($Glob -split '/')[0]
    if ($first -match '[*?]') { throw "$Where : glob '$Glob' must start with a literal directory (it bounds the walk of the source tree)." }
    if (@($Glob -split '/').Count -lt 2) { throw "$Where : glob '$Glob' must name a directory and something in it." }
}

function Get-GlobWalkRoot {
    # The literal leading directories of a glob: where the walk of the source tree for it starts.
    param([Parameter(Mandatory)][string] $Glob)
    $segments = @($Glob -split '/')
    $literal = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt ($segments.Count - 1); $i++) {
        if ($segments[$i] -match '[*?]') { break }
        $literal.Add($segments[$i])
    }
    return ($literal -join '/')
}

function Read-PortScopeRaw {
    # The scope file as an ordered object, validated. $null when the file is absent: a product with no scope file
    # has no NEW SOURCE status (rule 5), and says so in the report.
    param([Parameter(Mandatory)][string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $raw = $null
    try { $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json -ErrorAction Stop }
    catch { throw "$Path is not valid JSON: $($_.Exception.Message)" }
    if ($raw -isnot [pscustomobject]) { throw "$Path is not a JSON object." }
    $names = @($raw.PSObject.Properties.Name)
    if ('include' -notin $names -or @($raw.include).Count -eq 0) { throw "$Path has no 'include' list." }
    foreach ($glob in @($raw.include)) {
        if ($glob -isnot [string]) { throw "$Path : an 'include' entry is not a string." }
        Assert-ScopeGlob $glob "$Path include"
    }
    $seen = @{}
    if ('exclude' -in $names) {
        foreach ($entry in @($raw.exclude)) {
            if ($entry -isnot [pscustomobject]) { throw "$Path : an 'exclude' entry is not an object." }
            $entryNames = @($entry.PSObject.Properties.Name)
            foreach ($need in 'glob', 'reason') {
                if ($need -notin $entryNames -or [string]::IsNullOrWhiteSpace([string]$entry.$need)) { throw "$Path : an 'exclude' entry has no '$need' (a reason is required)." }
            }
            Assert-ScopeGlob ([string]$entry.glob) "$Path exclude"
            if ($seen.ContainsKey([string]$entry.glob)) { throw "$Path : exclude glob '$($entry.glob)' appears twice." }
            $seen[[string]$entry.glob] = $true
            $wild = ([string]$entry.glob) -match '[*?]'
            if ('sourceSha256' -in $entryNames) {
                if ($wild) { throw "$Path : exclude '$($entry.glob)' is a glob; only an exact path can be pinned to a hash." }
                if ([string]$entry.sourceSha256 -notmatch '^[0-9a-f]{64}$') { throw "$Path : exclude '$($entry.glob)': sourceSha256 is not a lower-case hex SHA-256." }
                if ('decidedOn' -notin $entryNames) { throw "$Path : exclude '$($entry.glob)' is pinned and needs 'decidedOn'." }
            }
            if ('decidedOn' -in $entryNames) { Assert-Date ([string]$entry.decidedOn) "$Path : exclude '$($entry.glob)' decidedOn" }
            if ('ticket' -in $entryNames -and [string]$entry.ticket -notmatch '^(?:TOURST-|S)\d{4}$') { throw "$Path : exclude '$($entry.glob)': ticket '$($entry.ticket)' is not TOURST-nnnn or Snnnn." }
        }
    }
    return $raw
}

function Get-PortScope {
    # The parsed scope: compiled include pattern, walk roots and the exclusions with their regexes. $null when the
    # file is absent.
    param([Parameter(Mandatory)][string] $Path)
    $raw = Read-PortScopeRaw $Path
    if ($null -eq $raw) { return $null }
    $includes = @($raw.include)
    $combined = '(?:' + (($includes | ForEach-Object { (ConvertTo-GlobRegex $_).TrimStart('^').TrimEnd('$') }) -join '|') + ')'
    $roots = @($includes | ForEach-Object { Get-GlobWalkRoot $_ } | Sort-Object -Unique)
    # A root nested inside another root is walked once, by the outer one.
    $roots = @($roots | Where-Object { $r = $_; -not ($roots | Where-Object { $_ -ne $r -and $r.StartsWith("$_/") }) })
    $rawExcludes = if ($raw.PSObject.Properties.Name -contains 'exclude') { @($raw.exclude) } else { @() }
    $excludes = foreach ($entry in $rawExcludes) {
        $names = @($entry.PSObject.Properties.Name)
        [pscustomobject]@{
            Glob      = [string]$entry.glob
            Regex     = [regex]::new((ConvertTo-GlobRegex ([string]$entry.glob)))
            Reason    = [string]$entry.reason
            Sha256    = if ('sourceSha256' -in $names) { [string]$entry.sourceSha256 } else { $null }
            DecidedOn = if ('decidedOn' -in $names) { [string]$entry.decidedOn } else { $null }
            Ticket    = if ('ticket' -in $names) { [string]$entry.ticket } else { $null }
        }
    }
    return [pscustomobject]@{
        Path     = $Path
        Include  = $includes
        Pattern  = [regex]::new('^' + $combined + '$', [System.Text.RegularExpressions.RegexOptions]::Compiled)
        Roots    = $roots
        Excludes = @($excludes)
    }
}

function Get-ScopeSourceFiles {
    # Every file of the source tree that an include glob matches, relative with forward slashes, sorted. The walk is
    # limited to the literal roots of the globs; a root that does not exist yields nothing.
    param([Parameter(Mandatory)] $Scope, [Parameter(Mandatory)][string] $SourceRoot)
    $found = [System.Collections.Generic.List[string]]::new()
    $prefixLength = $SourceRoot.TrimEnd('\').Length + 1
    foreach ($root in $Scope.Roots) {
        $directory = Join-Path $SourceRoot ($root -replace '/', '\')
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) { continue }
        foreach ($file in [System.IO.Directory]::EnumerateFiles($directory, '*', [System.IO.SearchOption]::AllDirectories)) {
            $relative = $file.Substring($prefixLength).Replace('\', '/')
            if ($Scope.Pattern.IsMatch($relative)) { $found.Add($relative) }
        }
    }
    $sorted = @($found | Sort-Object -Unique -CaseSensitive)
    return , $sorted
}

function Get-ScopeFindings {
    # Classifies every file inside the scope that has no ledger row: excluded (with the exclusion that covers it),
    # or NEW SOURCE. A pinned exclusion covers the file only while it hashes to the pinned value; after a change the
    # file is NEW SOURCE again with a note saying which decision went stale. Also lists the exclusions that cover
    # nothing (informative: a removed file, a glob that no longer matches).
    param([Parameter(Mandatory)] $Scope, [Parameter(Mandatory)][string] $SourceRoot, [Parameter(Mandatory)] $LedgerSources)
    $files = Get-ScopeSourceFiles $Scope $SourceRoot
    $newSource = [System.Collections.Generic.List[object]]::new()
    $excluded = [System.Collections.Generic.List[object]]::new()
    $used = @{}
    foreach ($file in $files) {
        if ($LedgerSources.Contains($file)) { continue }
        $cover = $null
        foreach ($exclusion in $Scope.Excludes) {
            if ($exclusion.Regex.IsMatch($file)) { $cover = $exclusion; break }
        }
        if ($null -eq $cover) {
            $newSource.Add([pscustomobject]@{ Source = $file; Note = $null })
            continue
        }
        $used[$cover.Glob] = $true
        if ($null -ne $cover.Sha256 -and (Get-FileSha256 (Join-Path $SourceRoot ($file -replace '/', '\'))) -ne $cover.Sha256) {
            $newSource.Add([pscustomobject]@{ Source = $file; Note = "the exclusion decided on $($cover.DecidedOn) covered an older version of this file" })
            continue
        }
        $excluded.Add([pscustomobject]@{ Source = $file; Glob = $cover.Glob; Reason = $cover.Reason; Ticket = $cover.Ticket })
    }
    $unused = @($Scope.Excludes | Where-Object { -not $used.ContainsKey($_.Glob) } | ForEach-Object { $_.Glob })
    return [pscustomobject]@{
        Files          = $files.Count
        NewSource      = @($newSource)
        Excluded       = @($excluded)
        UnusedExcludes = $unused
    }
}

function Save-PortScope {
    # Rewrites the scope file in its fixed shape: UTF-8 without BOM, LF endings, one include glob per line, one
    # exclusion object per line, every other property as it was. Written through a temp file, like the ledger.
    param([Parameter(Mandatory)][string] $Path, [Parameter(Mandatory)] $Raw)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('{')
    $properties = @($Raw.PSObject.Properties)
    for ($p = 0; $p -lt $properties.Count; $p++) {
        $name = $properties[$p].Name
        $value = $properties[$p].Value
        $comma = if ($p -lt ($properties.Count - 1)) { ',' } else { '' }
        $key = ConvertTo-Json $name -Compress -EscapeHandling Default
        if ($value -is [System.Array] -or $value -is [System.Collections.IList]) {
            $items = @($value)
            if ($items.Count -eq 0) { $lines.Add("  ${key}: []$comma"); continue }
            $lines.Add("  ${key}: [")
            for ($i = 0; $i -lt $items.Count; $i++) {
                $itemComma = if ($i -lt ($items.Count - 1)) { ',' } else { '' }
                $lines.Add('    ' + (ConvertTo-Json $items[$i] -Compress -Depth 10 -EscapeHandling Default) + $itemComma)
            }
            $lines.Add("  ]$comma")
        }
        else { $lines.Add("  ${key}: " + (ConvertTo-Json $value -Compress -Depth 10 -EscapeHandling Default) + $comma) }
    }
    $lines.Add('}')
    $staging = "$Path.writetmp"
    [System.IO.File]::WriteAllText($staging, (($lines -join "`n") + "`n"), [System.Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $staging -Destination $Path -Force
}
