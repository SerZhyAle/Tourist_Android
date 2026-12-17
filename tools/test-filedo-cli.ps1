#requires -Version 7.0
<#
.SYNOPSIS
    Fast self-test for tools/filedo-cli.ps1 (TOURST-0199, TOURST-0219).

.DESCRIPTION
    Verifies capability and option probing, UTF-8 decoding under an OEM cp866 console,
    single-file and batch directory SHA-256 hashing, file/directory copy (including empty
    subdirectories), move (including atomic file replacement and --no-undo), strict folder
    compare, ZIP creation (plain with level and -IncludeRoot via backup --include-root),
    archive entry listing/extraction/text reading (.zip and .apks), text-info, replace-text,
    process detection, wait helpers (including exited PID exit 11), permanent delete with
    --no-undo, friction/FixHint/JSONL logging, and native fallback under FILEDO_CLI_DISABLE=1
    inside an isolated scratch folder under temp/TOURST-0219/.

    Verdict line: FILEDO-CLI: PASS (<n> cases) | FILEDO-CLI: FAIL (<m> of <n> failed) | FILEDO-CLI: CANNOT VERIFY (<reason>).
    Exit codes: 0 all passed; 1 assertion failed; 2 could not verify (helper missing).
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0

$repoRoot = Split-Path -Parent $PSScriptRoot
$helperPath = Join-Path $PSScriptRoot 'filedo-cli.ps1'
if (-not (Test-Path -LiteralPath $helperPath -PathType Leaf)) {
    Write-Host 'FILEDO-CLI: CANNOT VERIFY (tools/filedo-cli.ps1 missing)'
    exit 2
}

. $helperPath

$script:pass = 0
$script:fail = 0
function Assert-Case([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) {
        $script:pass++
        Write-Host "ok   $Name"
    } else {
        $script:fail++
        Write-Host "FAIL $Name$(if ($Detail) { " ($Detail)" })"
    }
}

$scratchParent = Join-Path $repoRoot 'temp/TOURST-0219'
[void][IO.Directory]::CreateDirectory($scratchParent)
$scratch = Join-Path $scratchParent ('cli-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$savedDisable = $env:FILEDO_CLI_DISABLE
$savedLog = $env:FILEDO_CLI_FRICTION_LOG
Remove-Item Env:FILEDO_CLI_DISABLE -ErrorAction SilentlyContinue
Remove-Item Env:FILEDO_CLI_FRICTION_LOG -ErrorAction SilentlyContinue
Reset-FileDoCliCache

try {
    [void][IO.Directory]::CreateDirectory($scratch)
    $srcDir = Join-Path $scratch 'src'
    $subDir = Join-Path $srcDir 'nested'
    $emptySub = Join-Path $srcDir 'empty-sub'
    [void][IO.Directory]::CreateDirectory($subDir)
    [void][IO.Directory]::CreateDirectory($emptySub)

    $f1 = Join-Path $srcDir 'alpha.txt'
    $f2 = Join-Path $subDir 'beta.txt'
    $fUtf8 = Join-Path $subDir 'тест-їжак.txt'
    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText($f1, "alpha-content`n", $utf8NoBom)
    [IO.File]::WriteAllText($f2, "beta-content`n", $utf8NoBom)
    [IO.File]::WriteAllText($fUtf8, "привіт`n", $utf8NoBom)

    # 1. Capability & option probing
    $cli = Resolve-FileDoCli
    Assert-Case 'Resolve-FileDoCli finds filedo.exe' ($null -ne $cli -and (Test-Path -LiteralPath $cli.Exe -PathType Leaf))
    foreach ($op in @('hash', 'copy', 'move', 'delete', 'compare', 'backup', 'archive list', 'archive extract', 'query processes', 'wait', 'text-info', 'replace-text')) {
        Assert-Case "Capability '$op' discovered" (Test-FileDoCliOperation $op)
    }
    Assert-Case "Option 'backup'/'--include-root' discovered" (Test-FileDoCliOption -Operation 'backup' -Option '--include-root')
    Assert-Case "Option 'copy'/'--keep-empty-dirs' discovered" (Test-FileDoCliOption -Operation 'copy' -Option '--keep-empty-dirs')
    Assert-Case "Option 'move'/'--no-undo' discovered" (Test-FileDoCliOption -Operation 'move' -Option '--no-undo')
    Assert-Case "Option 'delete'/'--no-undo' discovered" (Test-FileDoCliOption -Operation 'delete' -Option '--no-undo')

    # 2. Single-file hash
    $native1 = (Get-FileHash -LiteralPath $f1 -Algorithm SHA256).Hash
    $gotLower = Get-FileDoSha256 -Path $f1
    $gotUpper = Get-FileDoSha256 -Path $f1 -Upper
    Assert-Case 'Get-FileDoSha256 lowercase matches native' ($gotLower -ceq $native1.ToLowerInvariant()) "got=$gotLower"
    Assert-Case 'Get-FileDoSha256 -Upper matches native' ($gotUpper -ceq $native1.ToUpperInvariant()) "got=$gotUpper"

    # 3. Batch directory hash map (including non-ASCII path under OEM cp866 console)
    $native2 = (Get-FileHash -LiteralPath $f2 -Algorithm SHA256).Hash.ToLowerInvariant()
    $nativeUtf8 = (Get-FileHash -LiteralPath $fUtf8 -Algorithm SHA256).Hash.ToLowerInvariant()
    [Text.Encoding]::RegisterProvider([Text.CodePagesEncodingProvider]::Instance)
    $savedOutEnc = $null
    try {
        try {
            $savedOutEnc = [Console]::OutputEncoding
            [Console]::OutputEncoding = [Text.Encoding]::GetEncoding(866)
        } catch {
            $savedOutEnc = $null
        }
        $map = Get-FileDoDirSha256Map -Path $srcDir
    } finally {
        if ($null -ne $savedOutEnc) { try { [Console]::OutputEncoding = $savedOutEnc } catch { } }
    }
    Assert-Case 'Get-FileDoDirSha256Map maps top-level file' ($map['alpha.txt'] -ceq $gotLower)
    Assert-Case 'Get-FileDoDirSha256Map maps nested file (forward slash)' ($map['nested/beta.txt'] -ceq $native2)
    Assert-Case 'Get-FileDoDirSha256Map maps full path' ($map[$f2] -ceq $native2)
    Assert-Case 'Get-FileDoDirSha256Map preserves non-ASCII path under cp866' ($map['nested/тест-їжак.txt'] -ceq $nativeUtf8)

    # 4. Copy (file -> dir, file -> renamed, overwrite, dir -> dir) & strict compare
    $dstDir = Join-Path $scratch 'dst'
    [void][IO.Directory]::CreateDirectory($dstDir)
    Copy-FileDoItem -Source $f1 -Destination $dstDir -Replace -Permanent
    Assert-Case 'Copy-FileDoItem file -> existing dir' (Test-Path -LiteralPath (Join-Path $dstDir 'alpha.txt') -PathType Leaf)

    $renamed = Join-Path $dstDir 'alpha-renamed.txt'
    Copy-FileDoItem -Source $f1 -Destination $renamed -Replace -Permanent
    Assert-Case 'Copy-FileDoItem file -> renamed file' ((Test-Path -LiteralPath $renamed -PathType Leaf) -and (Get-FileDoSha256 $renamed) -ceq $gotLower)

    [IO.File]::WriteAllText($f1, "alpha-v2`n", $utf8NoBom)
    $v2Hash = Get-FileDoSha256 -Path $f1
    Copy-FileDoItem -Source $f1 -Destination $renamed -Replace -Permanent
    Assert-Case 'Copy-FileDoItem overwrite -Replace -Permanent' ((Get-FileDoSha256 $renamed) -ceq $v2Hash)

    $treeDst = Join-Path $scratch 'tree-copy'
    Copy-FileDoItem -Source $srcDir -Destination $treeDst -Replace -Permanent
    Assert-Case 'Copy-FileDoItem dir -> new dir' (Test-Path -LiteralPath (Join-Path $treeDst 'nested/beta.txt') -PathType Leaf)
    Assert-Case 'Copy-FileDoItem preserves empty subdir' (Test-Path -LiteralPath (Join-Path $treeDst 'empty-sub') -PathType Container)
    Assert-Case 'Compare-FileDoDirs matches identical trees' (Compare-FileDoDirs -Left $srcDir -Right $treeDst)

    # 5. Move (file -> new file, file -> replace existing file, dir -> new dir)
    $movedFile = Join-Path $dstDir 'alpha-moved.txt'
    Move-FileDoItem -Source $renamed -Destination $movedFile -Replace -Permanent
    Assert-Case 'Move-FileDoItem file -> destination' ((Test-Path -LiteralPath $movedFile -PathType Leaf) -and -not (Test-Path -LiteralPath $renamed))

    $staging = Join-Path $dstDir 'alpha-moved.txt.tmp'
    [IO.File]::WriteAllText($staging, "alpha-v3`n", $utf8NoBom)
    Move-FileDoItem -Source $staging -Destination $movedFile -Replace -Permanent
    Assert-Case 'Move-FileDoItem replaces existing target file' ((-not (Test-Path -LiteralPath $staging)) -and ([IO.File]::ReadAllText($movedFile) -eq "alpha-v3`n"))

    $movedTree = Join-Path $scratch 'tree-moved'
    Move-FileDoItem -Source $treeDst -Destination $movedTree -Replace -Permanent
    Assert-Case 'Move-FileDoItem dir -> new dir' ((Test-Path -LiteralPath (Join-Path $movedTree 'nested/beta.txt') -PathType Leaf) -and -not (Test-Path -LiteralPath $treeDst))

    # 6. Zip (plain with level, -IncludeRoot via backup --include-root) and archive list/extract (.zip and .apks)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $plainZip = Join-Path $scratch 'plain.zip'
    New-FileDoZip -Source $srcDir -Destination $plainZip -Level 6
    $zp = [IO.Compression.ZipFile]::OpenRead($plainZip)
    try {
        $hasAlpha = $null -ne $zp.GetEntry('alpha.txt')
        $hasNested = $null -ne $zp.GetEntry('nested/beta.txt')
    } finally { $zp.Dispose() }
    Assert-Case 'New-FileDoZip plain contains alpha.txt and nested/beta.txt' ($hasAlpha -and $hasNested) "alpha=$hasAlpha nested=$hasNested"

    $rootZip = Join-Path $scratch 'with-root.zip'
    New-FileDoZip -Source $srcDir -Destination $rootZip -IncludeRoot
    $rootEntries = @(Get-FileDoZipEntry -Path $rootZip | ForEach-Object { $_.Name })
    Assert-Case 'New-FileDoZip -IncludeRoot prefixes entries with src/' (($rootEntries -contains 'src/alpha.txt') -and ($rootEntries -contains 'src/nested/beta.txt')) ($rootEntries -join ', ')
    Assert-Case 'Get-FileDoZipEntry preserves non-ASCII entry name' ($rootEntries -contains 'src/nested/тест-їжак.txt') ($rootEntries -join ', ')

    $apksZip = Join-Path $scratch 'sample.apks'
    New-FileDoZip -Source $srcDir -Destination $apksZip -Level 6
    $apksEntries = @(Get-FileDoZipEntry -Path $apksZip | ForEach-Object { $_.Name })
    Assert-Case 'Get-FileDoZipEntry lists .apks entries' (($apksEntries -contains 'alpha.txt') -and ($apksEntries -contains 'nested/beta.txt')) ($apksEntries -join ', ')

    $extracted = Join-Path $scratch 'extracted/beta.txt'
    $null = Expand-FileDoZipEntry -Path $apksZip -Entry 'nested/beta.txt' -Destination $extracted -Replace
    Assert-Case 'Expand-FileDoZipEntry extracts from .apks' ((Test-Path -LiteralPath $extracted -PathType Leaf) -and ([IO.File]::ReadAllText($extracted) -eq "beta-content`n"))
    $null = Expand-FileDoZipEntry -Path $apksZip -Entry 'nested/beta.txt' -Destination $extracted -Replace
    Assert-Case 'Expand-FileDoZipEntry -Replace overwrites existing file' ([IO.File]::ReadAllText($extracted) -eq "beta-content`n")

    $missingThrew = $false
    try { $null = Expand-FileDoZipEntry -Path $apksZip -Entry 'no-such-entry.bin' -Destination $extracted -Replace }
    catch { $missingThrew = ($_.Exception.Message -like '*carries no entry*') }
    Assert-Case 'Expand-FileDoZipEntry throws cleanly on missing entry' $missingThrew

    Assert-Case 'Get-FileDoZipEntryText reads UTF-8 entry text' ((Get-FileDoZipEntryText -Path $apksZip -Entry 'nested/тест-їжак.txt') -eq "привіт`n")
    Assert-Case 'Get-FileDoZipEntryText returns $null on missing entry' ($null -eq (Get-FileDoZipEntryText -Path $apksZip -Entry 'no-such-entry.txt'))

    # 7. text-info & replace-text
    $ti = Get-FileDoTextInfo -Path $f2
    Assert-Case 'Get-FileDoTextInfo returns data' ($null -ne $ti)
    $oldTxt = Join-Path $scratch 'old.txt'
    $newTxt = Join-Path $scratch 'new.txt'
    [IO.File]::WriteAllText($oldTxt, 'beta-content', $utf8NoBom)
    [IO.File]::WriteAllText($newTxt, 'beta-updated', $utf8NoBom)
    $null = Invoke-FileDoReplaceText -Path @($f2) -OldFile $oldTxt -NewFile $newTxt -Expect '1' -DryRun
    Assert-Case 'Invoke-FileDoReplaceText -DryRun leaves file unchanged' ([IO.File]::ReadAllText($f2) -eq "beta-content`n")
    $null = Invoke-FileDoReplaceText -Path @($f2) -OldFile $oldTxt -NewFile $newTxt -Expect '1'
    Assert-Case 'Invoke-FileDoReplaceText updates file' ([IO.File]::ReadAllText($f2) -eq "beta-updated`n")
    Assert-Case 'Compare-FileDoDirs detects modified tree' (-not (Compare-FileDoDirs -Left $srcDir -Right $movedTree))

    # 8. Process detection & wait
    $procProbe = Invoke-FileDoJson -Operation 'query processes' -Arguments @('query', 'processes', '--name', 'pwsh.exe')
    Assert-Case 'Invoke-FileDoJson query processes clean (no nohist friction)' ($procProbe.Ok -and -not $procProbe.Friction -and @($procProbe.Json.data.processes).Count -gt 0) $procProbe.Friction
    Assert-Case 'Test-FileDoProcessRunning detects pwsh' (Test-FileDoProcessRunning -Name 'pwsh')
    Assert-Case 'Test-FileDoProcessRunning absent exe is false' (-not (Test-FileDoProcessRunning -Name 'definitely-not-running-0199.exe'))
    Assert-Case 'Wait-FileDoPath --exists on file' (Wait-FileDoPath -Path $f1 -Condition exists -Timeout '2s')
    $waitLog = Join-Path $scratch 'wait-friction.jsonl'
    $env:FILEDO_CLI_FRICTION_LOG = $waitLog
    $waitExited = Wait-FileDoPid -ProcessId 999999 -Timeout '1s'
    Remove-Item Env:FILEDO_CLI_FRICTION_LOG -ErrorAction SilentlyContinue
    Assert-Case 'Wait-FileDoPid treats already-exited PID (exit 11) as satisfied without friction' ($waitExited -and -not (Test-Path -LiteralPath $waitLog))

    # 9. Delete
    Remove-FileDoItem -Path $movedFile -Permanent
    Assert-Case 'Remove-FileDoItem deletes file' (-not (Test-Path -LiteralPath $movedFile))
    Remove-FileDoItem -Path $movedTree -Permanent
    Assert-Case 'Remove-FileDoItem deletes folder tree' (-not (Test-Path -LiteralPath $movedTree))
    Remove-FileDoItem -Path (Join-Path $scratch 'missing-0199.txt') -Permanent
    Assert-Case 'Remove-FileDoItem missing path is no-op' $true

    # 10. Friction detection + FixHint + JSONL log
    $frictionLog = Join-Path $scratch 'friction.jsonl'
    $env:FILEDO_CLI_FRICTION_LOG = $frictionLog
    $badRes = Invoke-FileDoJson -Operation 'hash' -Arguments @('hash', '--definitely-invalid-flag-0199') 3>$null
    Assert-Case 'Invoke-FileDoJson flags friction & FixHint' (-not $badRes.Ok -and [bool]$badRes.Friction -and [bool]$badRes.FixHint)
    Assert-Case 'FILEDO_CLI_FRICTION_LOG receives JSONL row' ((Test-Path -LiteralPath $frictionLog -PathType Leaf) -and (@(Get-Content -LiteralPath $frictionLog).Count -ge 1))

    # 11. Native fallback (FILEDO_CLI_DISABLE=1)
    $env:FILEDO_CLI_DISABLE = '1'
    Reset-FileDoCliCache
    Assert-Case 'Fallback disables Resolve-FileDoCli' ($null -eq (Resolve-FileDoCli))
    Assert-Case 'Fallback Get-FileDoSha256 matches' ((Get-FileDoSha256 -Path $f1) -ceq $v2Hash)
    $fbMap = Get-FileDoDirSha256Map -Path $srcDir
    Assert-Case 'Fallback Get-FileDoDirSha256Map maps alpha.txt' ($fbMap['alpha.txt'] -ceq $v2Hash)
    $fbCopy = Join-Path $scratch 'fb-copy.txt'
    Copy-FileDoItem -Source $f1 -Destination $fbCopy -Replace -Permanent
    Assert-Case 'Fallback Copy-FileDoItem copies file' (Test-Path -LiteralPath $fbCopy -PathType Leaf)
    $fbTree = Join-Path $scratch 'fb-tree'
    Copy-FileDoItem -Source $srcDir -Destination $fbTree -Replace -Permanent
    Assert-Case 'Fallback Copy-FileDoItem copies directory tree' (Test-Path -LiteralPath (Join-Path $fbTree 'nested/beta.txt') -PathType Leaf)
    Assert-Case 'Fallback Copy-FileDoItem preserves empty subdir' (Test-Path -LiteralPath (Join-Path $fbTree 'empty-sub') -PathType Container)
    Assert-Case 'Fallback Compare-FileDoDirs matches identical trees' (Compare-FileDoDirs -Left $srcDir -Right $fbTree)
    $fbMove = Join-Path $scratch 'fb-moved.txt'
    Move-FileDoItem -Source $fbCopy -Destination $fbMove -Replace -Permanent
    Assert-Case 'Fallback Move-FileDoItem moves file' ((Test-Path -LiteralPath $fbMove -PathType Leaf) -and -not (Test-Path -LiteralPath $fbCopy))
    $fbZip = Join-Path $scratch 'fb.zip'
    New-FileDoZip -Source $srcDir -Destination $fbZip -Level 6
    $fbEntries = @(Get-FileDoZipEntry -Path $fbZip | ForEach-Object { $_.Name })
    Assert-Case 'Fallback New-FileDoZip + Get-FileDoZipEntry lists nested/beta.txt' ($fbEntries -contains 'nested/beta.txt')
    $fbExtracted = Join-Path $scratch 'fb-extracted.txt'
    $null = Expand-FileDoZipEntry -Path $fbZip -Entry 'nested/beta.txt' -Destination $fbExtracted -Replace
    Assert-Case 'Fallback Expand-FileDoZipEntry extracts entry' ([IO.File]::ReadAllText($fbExtracted) -eq "beta-updated`n")
    Assert-Case 'Fallback Get-FileDoZipEntryText reads UTF-8 entry' ((Get-FileDoZipEntryText -Path $fbZip -Entry 'nested/тест-їжак.txt') -eq "привіт`n")
    Assert-Case 'Fallback Get-FileDoZipEntryText returns $null on missing entry' ($null -eq (Get-FileDoZipEntryText -Path $fbZip -Entry 'missing.txt'))
    Assert-Case 'Fallback Wait-FileDoPid on exited PID returns true' (Wait-FileDoPid -ProcessId 999999 -Timeout '1s')
    $fbTi = Get-FileDoTextInfo -Path $f2
    Assert-Case 'Fallback Get-FileDoTextInfo returns files' (@($fbTi.files).Count -eq 1)
    $null = Invoke-FileDoReplaceText -Path @($f2) -OldFile $newTxt -NewFile $oldTxt -Expect '1'
    Assert-Case 'Fallback Invoke-FileDoReplaceText restores file' ([IO.File]::ReadAllText($f2) -eq "beta-content`n")
    Assert-Case 'Fallback Compare-FileDoDirs detects difference' (-not (Compare-FileDoDirs -Left $srcDir -Right $fbTree))
    Assert-Case 'Fallback Test-FileDoProcessRunning detects pwsh' (Test-FileDoProcessRunning -Name 'pwsh')
    Remove-FileDoItem -Path $fbMove -Permanent
    Assert-Case 'Fallback Remove-FileDoItem deletes file' (-not (Test-Path -LiteralPath $fbMove))
    Remove-FileDoItem -Path $fbTree -Permanent
    Assert-Case 'Fallback Remove-FileDoItem deletes folder tree' (-not (Test-Path -LiteralPath $fbTree))
} finally {
    if ($null -ne $savedDisable) { $env:FILEDO_CLI_DISABLE = $savedDisable } else { Remove-Item Env:FILEDO_CLI_DISABLE -ErrorAction SilentlyContinue }
    if ($null -ne $savedLog) { $env:FILEDO_CLI_FRICTION_LOG = $savedLog } else { Remove-Item Env:FILEDO_CLI_FRICTION_LOG -ErrorAction SilentlyContinue }
    Reset-FileDoCliCache
    Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
}

$ran = $script:pass + $script:fail
if ($script:fail -eq 0) {
    Write-Host "FILEDO-CLI: PASS ($ran cases)"
    exit 0
}
Write-Host "FILEDO-CLI: FAIL ($($script:fail) of $ran failed)"
exit 1
