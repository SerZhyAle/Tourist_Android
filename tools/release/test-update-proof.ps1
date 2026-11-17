#requires -Version 7.0
<#
.SYNOPSIS
    Verify that update proof refuses an occupied emulator and mismatched prior packages before any device write.
.NOTES
    Uses synthetic Android tools and APKs only. Exit codes: 0 PASS, 1 FAIL, 2 fixture unavailable.
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_release.ps1')
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $compiler -PathType Leaf)) { Write-Output 'update-proof-selftest: COULD NOT VERIFY (C# compiler unavailable)'; exit 2 }

$fixture = Join-Path $script:RepoRoot ("temp\release-tests\" + [guid]::NewGuid().ToString('N'))
$buildTools = Join-Path $fixture 'sdk\build-tools\1.0.0'
$platformTools = Join-Path $fixture 'sdk\platform-tools'
$oldAndroidHome = $env:ANDROID_HOME
$oldInstalled = $env:TOURIST_TEST_INSTALLED
$oldMutation = $env:TOURIST_TEST_MUTATION
$oldScenario = $env:TOURIST_TEST_SCENARIO
$oldState = $env:TOURIST_TEST_STATE
try {
    New-Item -ItemType Directory -Force -Path $buildTools, $platformTools | Out-Null
    $source = Join-Path $fixture 'FakeAndroidTool.cs'
    @'
using System;
using System.IO;
class FakeAndroidTool {
    static int Main(string[] args) {
        string tool = Path.GetFileNameWithoutExtension(Environment.GetCommandLineArgs()[0]).ToLowerInvariant();
        if (tool == "aapt2") {
            bool candidate = args[args.Length - 1].Contains("candidate");
            bool other = args[args.Length - 1].Contains("other");
            Console.WriteLine("package: name='" + (other ? "com.sza.other" : "com.sza.tourist") + "' versionCode='" + (candidate || other ? "101" : "100") + "' versionName='2.60.9262.322'");
            Console.WriteLine("sdkVersion:'26'");
            Console.WriteLine("targetSdkVersion:'36'");
            return 0;
        }
        if (tool == "apksigner") {
            Console.WriteLine("Signer #1 certificate DN: CN=Release");
            Console.WriteLine("Signer #1 certificate SHA-256 digest: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef");
            return 0;
        }
        if (tool == "adb") {
            string joined = String.Join(" ", args);
            if (joined.Contains("get-state")) { Console.WriteLine("device"); return 0; }
            if (joined.Contains("pm list packages")) {
                if (Environment.GetEnvironmentVariable("TOURIST_TEST_INSTALLED") == "yes") Console.WriteLine("package:com.sza.tourist");
                return 0;
            }
            if (joined.Contains("getprop")) { Console.WriteLine("fixture"); return 0; }
            string scenario = Environment.GetEnvironmentVariable("TOURIST_TEST_SCENARIO");
            string state = Environment.GetEnvironmentVariable("TOURIST_TEST_STATE");
            if (scenario == "preserved" || scenario == "changed") {
                if (joined.Contains("shell id -u")) { Console.WriteLine("0"); return 0; }
                if (joined.Contains("install -r")) { File.WriteAllText(state, "candidate"); Console.WriteLine("Success"); return 0; }
                if (joined.Contains(" install ")) { File.WriteAllText(state, "prior"); Console.WriteLine("Success"); return 0; }
                bool updated = File.Exists(state) && File.ReadAllText(state) == "candidate";
                if (joined.Contains("dumpsys package")) {
                    Console.WriteLine("versionCode=" + (updated ? "101" : "100"));
                    Console.WriteLine("firstInstallTime=fixture-time");
                    Console.WriteLine("lastUpdateTime=" + (updated ? "updated" : "installed"));
                    return 0;
                }
                if (joined.Contains("sha256sum")) {
                    Console.WriteLine(new string(scenario == "changed" && updated ? 'b' : 'a', 64) + "  ./files/settings.json");
                    return 0;
                }
            }
            File.WriteAllText(Environment.GetEnvironmentVariable("TOURIST_TEST_MUTATION"), joined);
            Console.WriteLine("Unexpected device mutation");
            return 1;
        }
        return 1;
    }
}
'@ | Set-Content -LiteralPath $source -Encoding utf8
    $fake = Join-Path $fixture 'FakeAndroidTool.exe'
    & $compiler /nologo /target:exe "/out:$fake" $source
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile the fake Android tools.' }
    Copy-Item -LiteralPath $fake -Destination (Join-Path $buildTools 'aapt2.exe')
    Copy-Item -LiteralPath $fake -Destination (Join-Path $buildTools 'apksigner.exe')
    Copy-Item -LiteralPath $fake -Destination (Join-Path $platformTools 'adb.exe')
    $prior = Join-Path $fixture 'prior.apk'
    $candidate = Join-Path $fixture 'candidate.apk'
    $other = Join-Path $fixture 'other.apk'
    foreach ($file in @($prior, $candidate, $other)) { Set-Content -LiteralPath $file -Value 'synthetic fixture' }
    $env:ANDROID_HOME = Join-Path $fixture 'sdk'
    $env:TOURIST_TEST_MUTATION = Join-Path $fixture 'unexpected-device-write.txt'
    $env:TOURIST_TEST_SCENARIO = ''
    $cases = @(
        @{ name = 'occupied'; installed = 'yes'; candidate = $candidate; failure = 'device-clear' },
        @{ name = 'same-version'; installed = 'no'; candidate = $prior; failure = 'order' },
        @{ name = 'different-id'; installed = 'no'; candidate = $other; failure = 'identity' })
    foreach ($case in $cases) {
        $out = Join-Path $fixture $case.name
        New-Item -ItemType Directory -Force -Path $out | Out-Null
        $env:TOURIST_TEST_INSTALLED = $case.installed
        $log = Join-Path $out 'proof.log'
        & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'update-proof.ps1') -Serial 'emulator-9999' `
            -Prior $prior -Candidate $case.candidate -Out $out -NoLaunch *> $log
        if ($LASTEXITCODE -ne 1 -or (Test-Path -LiteralPath $env:TOURIST_TEST_MUTATION)) { throw "$($case.name) did not refuse before a device write." }
        $resultPath = Get-ChildItem -LiteralPath $out -Filter 'update-proof-*.json' -File | Select-Object -First 1
        if (-not $resultPath) { throw "$($case.name) wrote no proof." }
        $result = Get-Content -LiteralPath $resultPath.FullName -Raw -Encoding utf8 | ConvertFrom-Json
        if ($result.verdict -ne 'FAIL' -or -not ($result.steps | Where-Object { $_.id -eq $case.failure -and $_.status -eq 'FAIL' })) {
            throw "$($case.name) did not record the expected failed precondition."
        }
    }
    $out = Join-Path $fixture 'existing-proof'
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    $existingProof = Join-Path $out 'update-proof-candidate.json'
    Set-Content -LiteralPath $existingProof -Value 'previous proof'
    $env:TOURIST_TEST_INSTALLED = 'no'
    & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'update-proof.ps1') -Serial 'emulator-9999' `
        -Prior $prior -Candidate $candidate -Out $out -NoLaunch *> (Join-Path $out 'proof.log')
    if ($LASTEXITCODE -ne 2 -or (Get-Content -LiteralPath $existingProof -Raw).Trim() -ne 'previous proof' -or
        (Test-Path -LiteralPath $env:TOURIST_TEST_MUTATION)) { throw 'An existing proof was not preserved before device writes.' }
    foreach ($scenario in 'preserved', 'changed') {
        $out = Join-Path $fixture $scenario
        New-Item -ItemType Directory -Force -Path $out | Out-Null
        $env:TOURIST_TEST_SCENARIO = $scenario
        $env:TOURIST_TEST_STATE = Join-Path $out 'device-state.txt'
        & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'update-proof.ps1') -Serial 'emulator-9999' `
            -Prior $prior -Candidate $candidate -Out $out -NoLaunch *> (Join-Path $out 'proof.log')
        $expectedExit = if ($scenario -eq 'preserved') { 0 } else { 1 }
        if ($LASTEXITCODE -ne $expectedExit -or (Test-Path -LiteralPath $env:TOURIST_TEST_MUTATION)) { throw "$scenario update returned the wrong result." }
        $proof = Get-Content -LiteralPath (Join-Path $out 'update-proof-candidate.json') -Raw -Encoding utf8 | ConvertFrom-Json
        $data = @($proof.steps | Where-Object id -eq 'data')
        $expectedStatus = if ($scenario -eq 'preserved') { 'PASS' } else { 'FAIL' }
        if ($data.Count -ne 1 -or $data[0].status -ne $expectedStatus) { throw "$scenario data hashes were judged incorrectly." }
    }
    Write-Output 'update-proof-selftest: PASS (safety preconditions, preserved data and changed data on synthetic Android tools)'
    exit 0
} catch {
    Write-Error "update-proof-selftest: FAIL - $($_.Exception.Message)" -ErrorAction Continue
    exit 1
} finally {
    $env:ANDROID_HOME = $oldAndroidHome
    $env:TOURIST_TEST_INSTALLED = $oldInstalled
    $env:TOURIST_TEST_MUTATION = $oldMutation
    $env:TOURIST_TEST_SCENARIO = $oldScenario
    $env:TOURIST_TEST_STATE = $oldState
}
