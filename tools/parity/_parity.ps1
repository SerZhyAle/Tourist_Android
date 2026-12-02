# Kit parity map core - shared by the scripts of tools/parity (S0051, CLAUDE.md section 2 rule 3's ledger sibling).
# Dot-sourced, never run directly.
#
# docs/kit-parity.jsonl is one JSON object per line, one line per FastMediaSorter feature record that is inside the
# kit scope. It is this product's detailed map of the function-level question "does the kit have what FastMediaSorter
# ships?"; the catalog contract FUNCTION-PARITY says such a map stays in the product and agrees with its column of the
# family register. Fields:
#   id           the feature record id of FastMediaSorter's docs/ALL_FEATURES.jsonl (required)
#   name, area, spec   copied from that record, for the reader (name and area required)
#   state        present | absent-by-design | gap (required)
#   form         phone | watch | both - the form factor the record describes (required)
#   surface      present: repo-relative files that carry the behaviour here (required, each must exist)
#   proof        present: repo-relative test files that prove it; empty is allowed only with a note
#   group        absent-by-design: the key of a group of docs/kit-parity-scope.json, which carries basis and reason
#   ticket       gap: the Sxxxx ticket of this repository that closes it (required, must be in the journal)
#   variants     optional: per distribution variant (store, noLegal) one of present | gap | absent-by-design |
#                not-applicable; a row with a gap variant must be state gap
#   exception    gap only, optional (S0053): the owner accepted shipping with this gap - an object { acceptedOn, by
#                (owner), evidence (where the acceptance is written), note (why) }. It has no end date (S0086, the
#                catalog's no-deadlines rule): it stands until the ticket closes the gap.
#   note         free text; required for a present row with no proof
#   reviewedOn   yyyy-MM-dd (required)
#
# docs/kit-parity-scope.json says which records need a row: areas (every active record of the area), includeText (a
# regex over id, name and description, for the other areas), includeIds (explicit), and groups (the reason of every
# absent-by-design row). The check reads FastMediaSorter and never writes to it.

Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot '..\port-ledger\_ledger.ps1')

$script:ParityMapFile = Join-Path $script:RepoRoot 'docs\kit-parity.jsonl'
$script:ParityScopeFile = Join-Path $script:RepoRoot 'docs\kit-parity-scope.json'
$script:JournalFile = Join-Path $script:RepoRoot 'PLAN\spec-catalog.jsonl'
$script:ParityStates = @('present', 'absent-by-design', 'gap')
$script:ParityForms = @('phone', 'watch', 'both')
$script:ParityVariantStates = @('present', 'gap', 'absent-by-design', 'not-applicable')
$script:ParityBases = @('handoff-non-goal', 'handoff-source-map', 'owner-decision', 'recorded-decision', 'agent-decision', 'keyword-noise')
$script:ParityFieldOrder = @('id', 'name', 'area', 'spec', 'state', 'form', 'surface', 'proof', 'ticket', 'group', 'variants', 'exception', 'note', 'reviewedOn')

function Get-Prop {
    # Optional property of a parsed JSON object, or $null.
    param($Object, [string] $Name)
    $p = $Object.PSObject.Properties[$Name]
    if ($p) { $p.Value } else { $null }
}

function Test-RepoRelativePath {
    param([string] $Path)
    -not ([string]::IsNullOrWhiteSpace($Path) -or $Path -match '^[A-Za-z]:' -or $Path.StartsWith('/') -or $Path.Contains('\') -or ($Path -split '/') -contains '..')
}

function Get-ParityScope {
    param([string] $ScopeFile)
    $file = if ($ScopeFile) { $ScopeFile } else { $script:ParityScopeFile }
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Scope file '$file' not found." }
    $scope = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($f in 'inventory', 'areas', 'includeText', 'includeIds', 'groups') {
        if (-not $scope.PSObject.Properties[$f]) { throw "Scope file '$file' has no field '$f'." }
    }
    try { [void][regex]::new($scope.includeText) } catch { throw "Scope file '$file': includeText is not a valid regular expression: $($_.Exception.Message)" }
    foreach ($g in @($scope.groups)) {
        foreach ($f in 'key', 'basis', 'reason') {
            if (-not $g.PSObject.Properties[$f] -or [string]::IsNullOrWhiteSpace([string]$g.$f)) { throw "Scope file '$file': a group has no '$f'." }
        }
        if ($g.basis -notin $script:ParityBases) { throw "Scope file '$file': group '$($g.key)' has basis '$($g.basis)', expected one of $($script:ParityBases -join ', ')." }
    }
    return $scope
}

function Get-FeatureInventory {
    # Active records of the source inventory. A missing or malformed inventory is a check that could not run.
    param([Parameter(Mandatory)][string] $SourceRoot, [Parameter(Mandatory)] $Scope)
    $path = Join-Path $SourceRoot ($Scope.inventory -replace '/', '\')
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Feature inventory '$path' not found." }
    $records = [System.Collections.Generic.List[object]]::new()
    $n = 0
    foreach ($line in [System.IO.File]::ReadLines($path, [System.Text.Encoding]::UTF8)) {
        $n++
        if (-not $line.Trim()) { continue }
        try { $records.Add(($line | ConvertFrom-Json)) } catch { throw "Feature inventory '$path' line ${n}: not JSON." }
    }
    return @($records | Where-Object { (Get-Prop $_ 'status') -eq 'active' })
}

function Test-InParityScope {
    param([Parameter(Mandatory)] $Record, [Parameter(Mandatory)] $Scope)
    if ($Record.area -in @($Scope.areas)) { return $true }
    if ($Record.id -in @($Scope.includeIds)) { return $true }
    $text = "$($Record.id) $($Record.name) $(Get-Prop $Record 'description')"
    return [regex]::IsMatch($text, $Scope.includeText)
}

function Get-JournalTicketIds {
    param([string] $Journal)
    $file = if ($Journal) { $Journal } else { $script:JournalFile }
    # The set is returned with the unary comma: an empty set returned bare unrolls to $null, and a judged tree with no
    # PLAN/ (the journal is local and untracked) then failed the release with "Cannot bind argument to parameter
    # 'TicketIds' because it is null" instead of judging the rows.
    $ids = [System.Collections.Generic.HashSet[string]]::new()
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return , $ids }
    # Two id shapes name a ticket since the prefix migration (S0095): TOURST-nnnn, and the Snnnn it was called before,
    # kept in the row's formerIds; a closed ticket keeps its Snnnn as its id.
    $text = Get-Content -LiteralPath $file -Raw -Encoding UTF8
    foreach ($m in [regex]::Matches($text, '"id"\s*:\s*"((?:TOURST-|S)\d{4})"')) { [void]$ids.Add($m.Groups[1].Value) }
    foreach ($list in [regex]::Matches($text, '"formerIds"\s*:\s*\[([^\]]*)\]')) {
        foreach ($m in [regex]::Matches($list.Groups[1].Value, '(?:TOURST-|S)\d{4}')) { [void]$ids.Add($m.Value) }
    }
    return , $ids
}

function Get-ParityRows {
    # Rows in file order, each with its line number. A malformed line is a check that could not run.
    param([string] $MapFile)
    $file = if ($MapFile) { $MapFile } else { $script:ParityMapFile }
    $rows = [System.Collections.Generic.List[object]]::new()
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $rows }
    $n = 0
    foreach ($line in [System.IO.File]::ReadLines($file, [System.Text.Encoding]::UTF8)) {
        $n++
        if (-not $line.Trim()) { continue }
        try { $row = $line | ConvertFrom-Json } catch { throw "Parity map '$file' line ${n}: not JSON." }
        $row | Add-Member -NotePropertyName _line -NotePropertyValue $n -Force
        $rows.Add($row)
    }
    return $rows
}

function Test-ParityRow {
    # Problems of one row, as strings; an empty list means the row is valid.
    param([Parameter(Mandatory)] $Row, [Parameter(Mandatory)] $Scope, [Parameter(Mandatory)][string] $DestinationRoot, [Parameter(Mandatory)][AllowEmptyCollection()] $TicketIds)
    $p = [System.Collections.Generic.List[string]]::new()
    foreach ($f in 'id', 'name', 'area', 'state', 'form', 'reviewedOn') {
        $v = Get-Prop $Row $f
        if ($null -eq $v -or [string]::IsNullOrWhiteSpace([string]$v)) { $p.Add("no '$f'") }
    }
    $state = [string](Get-Prop $Row 'state')
    if ($state -and $state -notin $script:ParityStates) { $p.Add("state '$state' is not one of $($script:ParityStates -join ', ')") }
    $form = [string](Get-Prop $Row 'form')
    if ($form -and $form -notin $script:ParityForms) { $p.Add("form '$form' is not one of $($script:ParityForms -join ', ')") }
    $reviewed = [string](Get-Prop $Row 'reviewedOn')
    if ($reviewed -and $reviewed -notmatch '^\d{4}-\d{2}-\d{2}$') { $p.Add("reviewedOn '$reviewed' is not yyyy-MM-dd") }
    $surface = @(Get-Prop $Row 'surface' | Where-Object { $null -ne $_ })
    $proof = @(Get-Prop $Row 'proof' | Where-Object { $null -ne $_ })
    foreach ($path in @($surface) + @($proof)) {
        if (-not (Test-RepoRelativePath ([string]$path))) { $p.Add("path '$path' must be repo-relative with forward slashes"); continue }
        if (-not (Test-Path -LiteralPath (Join-Path $DestinationRoot ([string]$path)) -PathType Leaf)) { $p.Add("file '$path' does not exist") }
    }
    switch ($state) {
        'present' {
            if ($surface.Count -eq 0) { $p.Add('present row names no surface') }
            if ($proof.Count -eq 0 -and [string]::IsNullOrWhiteSpace([string](Get-Prop $Row 'note'))) { $p.Add('present row has no proof and no note saying why') }
        }
        'absent-by-design' {
            $group = [string](Get-Prop $Row 'group')
            if (-not $group) { $p.Add('absent-by-design row names no group') }
            elseif ($group -notin @($Scope.groups | ForEach-Object { $_.key })) { $p.Add("group '$group' is not in the scope file") }
        }
        'gap' {
            $ticket = [string](Get-Prop $Row 'ticket')
            if (-not $ticket) { $p.Add('gap row names no ticket') }
            elseif ($ticket -notmatch '^(?:TOURST-|S)\d{4}$') { $p.Add("ticket '$ticket' is not a TOURST-nnnn or Snnnn id") }
            elseif (-not $TicketIds.Contains($ticket)) { $p.Add("ticket '$ticket' is not in the journal") }
        }
    }
    $exception = Get-Prop $Row 'exception'
    if ($null -ne $exception) {
        if ($state -ne 'gap') { $p.Add("an exception belongs to a gap row, not to state '$state'") }
        foreach ($f in 'acceptedOn', 'by', 'evidence', 'note') {
            $v = Get-Prop $exception $f
            if ($null -eq $v -or [string]::IsNullOrWhiteSpace([string]$v)) { $p.Add("exception has no '$f'") }
        }
        $by = [string](Get-Prop $exception 'by')
        if ($by -and $by -ne 'owner') { $p.Add("exception 'by' is '$by'; only the owner accepts a gap, write 'owner'") }
        $accepted = [string](Get-Prop $exception 'acceptedOn')
        if ($accepted -and $accepted -notmatch '^\d{4}-\d{2}-\d{2}$') { $p.Add("exception acceptedOn '$accepted' is not yyyy-MM-dd") }
    }
    $variants = Get-Prop $Row 'variants'
    if ($variants) {
        $anyGap = $false
        foreach ($v in $variants.PSObject.Properties) {
            if ($v.Value -notin $script:ParityVariantStates) { $p.Add("variant '$($v.Name)' is '$($v.Value)', expected one of $($script:ParityVariantStates -join ', ')") }
            if ($v.Value -eq 'gap') { $anyGap = $true }
        }
        if ($anyGap -and $state -ne 'gap') { $p.Add("a variant is a gap, so state must be gap, not '$state'") }
    }
    return , $p
}

function Get-GapAcceptance {
    # 'active' while a gap row carries an owner exception, 'none' without one (S0053; no end date since S0086, the
    # catalog's no-deadlines rule: the acceptance stands until the ticket closes the gap). A row that is not a gap is
    # always 'none'. The row is judged valid or not by Test-ParityRow; an exception not by the owner is never active.
    param([Parameter(Mandatory)] $Row)
    if ([string](Get-Prop $Row 'state') -ne 'gap') { return 'none' }
    $exception = Get-Prop $Row 'exception'
    if ($null -eq $exception) { return 'none' }
    if ([string](Get-Prop $exception 'by') -ne 'owner') { return 'none' }
    return 'active'
}

function Save-ParityRows {
    # Atomic, UTF-8 without BOM, LF endings, sorted by id so a change is a one-line diff.
    param([Parameter(Mandatory)] $Rows, [string] $MapFile)
    $file = if ($MapFile) { $MapFile } else { $script:ParityMapFile }
    $lines = foreach ($row in ($Rows | Sort-Object { [string]$_.id })) {
        $o = [ordered]@{}
        foreach ($f in $script:ParityFieldOrder) { $v = Get-Prop $row $f; if ($null -ne $v) { $o[$f] = $v } }
        foreach ($prop in $row.PSObject.Properties) { if ($prop.Name -ne '_line' -and -not $o.Contains($prop.Name)) { $o[$prop.Name] = $prop.Value } }
        $o | ConvertTo-Json -Compress -Depth 6
    }
    $tmp = "$file.tmp"
    [System.IO.File]::WriteAllText($tmp, (($lines -join "`n") + "`n"), [System.Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $tmp -Destination $file -Force
}
