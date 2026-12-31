<#
.SYNOPSIS
    Baut das in config/upstream.json festgelegte Perl aus dem offiziellen
    Quellcode mit MinGW-w64 (GCC) und erzeugt daraus ein kompaktes Paket.

.DESCRIPTION
    1. Laedt Perl-Quellcode und Compiler und prueft Groesse und SHA-256.
       Bei Abweichung wird abgebrochen - es gibt keine Option, das zu ueberspringen.
    2. Entpackt beides nach work\ (keine Installation, keine Adminrechte).
    3. Kompiliert Perl. Die Laufzeitbibliotheken des Compilers werden statisch
       eingebunden; das fertige Perl braucht nur DLLs, die zu Windows gehoeren.
    4. Optional (-RunPerlTests): Perls eigene Testsuite.
    5. Entfernt Dokumentation und Entwicklerdateien, macht das Paket
       verschiebbar und schreibt eine Dateiliste mit Pruefsummen.

    Ergebnis: work\perl-build\<Version>-<Kennung>\perl und files.sha256.
    Die Kennung haengt von Quellcode, Compiler und den Build-Skripten ab. Ein
    vorhandenes passendes Paket wird wiederverwendet. Dauer sonst etwa 5-10 Minuten.

.PARAMETER RunPerlTests
    Perls Testsuite ausfuehren (dauert etwa eine halbe Stunde). Bei
    jeder neuen Perl- oder Compiler-Version verwenden, siehe docs/MAINTENANCE.md.

.PARAMETER Force
    Neu bauen, auch wenn ein passendes Paket vorhanden ist. Der Compiler wird dabei
    aus dem geprueften Archiv frisch entpackt. Fuer Release-Builds verwenden.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\build-perl.ps1
#>
[CmdletBinding()]
param(
    [string]$UpstreamConfig,
    [string]$WorkDir,
    [string]$DownloadDir,
    [int]$Jobs = [Math]::Min(8, [Environment]::ProcessorCount),
    [switch]$RunPerlTests,
    [switch]$Force
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
if (-not $WorkDir) { $WorkDir = Join-Path $root 'work' }
if (-not $DownloadDir) { $DownloadDir = Join-Path $WorkDir 'downloads' }
$cfg = Get-UpstreamConfig $UpstreamConfig
$perl = $cfg.perl
$gcc = $cfg.compiler
$tar = Join-Path $env:SystemRoot 'System32\tar.exe'

# Hilfsfunktionen, die das Ergebnis beeinflussen, gehoeren zur Kennung.
$helpers = foreach ($name in 'Invoke-Native', 'ConvertTo-CommandLineArgument', 'New-CleanDirectory', 'Write-FileManifest') {
    Get-StringSha256 ((Get-Command $name -CommandType Function).Definition.Replace("`r`n", "`n"))
}
$keyParts = @($perl.sha256, $gcc.sha256, (Get-TextSha256 $PSCommandPath), (Get-TextSha256 (Join-Path $PSScriptRoot 'lib\relocate-config.pl'))) + $helpers
$key = (Get-StringSha256 ($keyParts -join '|')).Substring(0, 10)
$buildDir = Join-Path $WorkDir "perl-build\$($perl.version)-$key"
$package = Join-Path $buildDir 'perl'
$manifest = Join-Path $buildDir 'files.sha256'

# Vor dem Download pruefen. Perls Windows-Makefile vertraegt keine Leerzeichen und Sonderzeichen im Pfad.
if ($buildDir -notmatch '^[A-Za-z]:[A-Za-z0-9\\._+-]+$') {
    throw "Perl laesst sich nur in einem Ordner ohne Leerzeichen, Umlaute und Sonderzeichen bauen: $buildDir. Repository verschieben oder -WorkDir angeben."
}
if ($buildDir.Length -gt 100) { throw "Der Build-Ordner ist zu tief verschachtelt (Windows-Pfadlaenge): $buildDir" }

# ---------------------------------------------------------------------------
Write-Step "Quellcode und Compiler beschaffen (Perl $($perl.version), GCC $($gcc.version))"
$perlArchive = Join-Path $DownloadDir $perl.archiveFileName
$gccArchive = Join-Path $DownloadDir $gcc.archiveFileName
Get-VerifiedDownload -Urls $perl.urls -OutFile $perlArchive -Sha256 $perl.sha256 -Size $perl.size
Get-VerifiedDownload -Urls $gcc.urls -OutFile $gccArchive -Sha256 $gcc.sha256 -Size $gcc.size


if ((Test-Path -LiteralPath $manifest) -and -not $Force -and -not $RunPerlTests) {
    $problem = Test-FileManifest $package $manifest
    if (-not $problem) {
        Write-Ok "Vorhandenes Paket wird wiederverwendet: $package"
        Write-Output ([pscustomobject]@{ PackageDir = $package; Manifest = $manifest })
        return
    }
    Write-Warning "Vorhandenes Paket ist beschaedigt und wird neu gebaut: $problem"
}

# ---------------------------------------------------------------------------
Write-Step 'Entpacken'
$toolchain = Join-Path $WorkDir "toolchain\$($gcc.sha256.Substring(0, 10))"
$toolchainReady = Join-Path $toolchain '.vollstaendig'
if ($Force -or -not (Test-Path -LiteralPath $toolchainReady)) {
    Write-Info "Compiler nach $toolchain (dauert einen Moment)"
    New-CleanDirectory $toolchain | Out-Null
    $r = Invoke-Native -FilePath $tar -Arguments @('-xf', $gccArchive, '-C', $toolchain)
    if ($r.ExitCode -ne 0) { throw "Compiler laesst sich nicht entpacken: $($r.Output)" }
    [IO.File]::WriteAllText($toolchainReady, $gcc.sha256)
}
$ccHome = Join-Path $toolchain 'mingw64'
if (-not (Test-Path -LiteralPath (Join-Path $ccHome 'bin\gcc.exe'))) { throw "gcc.exe fehlt im Compiler-Archiv: $ccHome" }

New-CleanDirectory $buildDir | Out-Null
$srcRoot = New-CleanDirectory (Join-Path $buildDir 'src')
$r = Invoke-Native -FilePath $tar -Arguments @('-xf', $perlArchive, '-C', $srcRoot)
if ($r.ExitCode -ne 0) { throw "Quellcode laesst sich nicht entpacken: $($r.Output)" }
$src = Join-Path $srcRoot "perl-$($perl.version)"
if (-not (Test-Path -LiteralPath (Join-Path $src 'win32\GNUmakefile'))) { throw "win32\GNUmakefile fehlt im Quellcode: $src" }
# Perls Makefile ruft GNU Make unter dem Namen "gmake" auf.
$tools = New-CleanDirectory (Join-Path $buildDir 'tools')
Copy-Item -LiteralPath (Join-Path $ccHome 'bin\mingw32-make.exe') -Destination (Join-Path $tools 'gmake.exe')
Write-Ok 'Quellcode und Compiler entpackt'

# ---------------------------------------------------------------------------
$inst = Join-Path $buildDir 'inst'
# Nur Compiler und Windows im PATH: Cygwin, Git, Strawberry Perl usw. wuerden den
# Build sonst beeinflussen. USERNAME steht spaeter in Perls Konfiguration.
$buildEnv = @{
    PATH = "$tools;$ccHome\bin;$env:SystemRoot\System32;$env:SystemRoot;$env:SystemRoot\System32\Wbem"
    USERNAME = 'perl4latex'; PERL5LIB = $null; PERLLIB = $null; PERL5OPT = $null; PERL5DB = $null
    MAKEFLAGS = $null; CPATH = $null; LIBRARY_PATH = $null; C_INCLUDE_PATH = $null
    NoDefaultCurrentDirectoryInExePath = $null
    TEST_JOBS = $Jobs; PERL_SKIP_TTY_TEST = '1'
}
# -static: libgcc, libstdc++ und winpthreads einbinden statt als DLL zu verlangen.
$makeArgs = @('CCTYPE=GCC', "CCHOME=$ccHome", "INST_TOP=$inst", 'USE_NO_REGISTRY=define', 'LINK_DBG=-s -static', 'EMAIL=perl4latex')

function Invoke-Make([string]$Name, [string[]]$Arguments, [int]$TimeoutSec) {
    $log = Join-Path $buildDir "$Name.log"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-Native -FilePath (Join-Path $tools 'gmake.exe') -WorkingDirectory (Join-Path $src 'win32') `
        -Environment $buildEnv -Arguments ($Arguments + $makeArgs) -TimeoutSec $TimeoutSec
    [IO.File]::WriteAllText($log, $r.StdOut + "`r`n=== stderr ===`r`n" + $r.StdErr, (New-Object Text.UTF8Encoding $true))
    if ($r.ExitCode -ne 0) {
        $tail = (($r.StdOut + $r.StdErr) -split "`r?`n" | Select-Object -Last 25) -join "`n"
        throw "Schritt '$Name' fehlgeschlagen (Exit-Code $($r.ExitCode)). Protokoll: $log`n$tail"
    }
    Write-Ok ("{0}: {1:0.0} Minuten" -f $Name, $watch.Elapsed.TotalMinutes)
    return $r
}

Write-Step "Perl $($perl.version) kompilieren ($Jobs parallele Prozesse, etwa 5 Minuten)"
Invoke-Make 'compile' @("-j$Jobs") 3600 | Out-Null
if ($RunPerlTests) {
    Write-Step 'Perls eigene Testsuite (dauert lange)'
    $r = Invoke-Make 'test' @('test-notty') 21600
    Write-Ok (($r.StdOut -split "`r?`n" | Where-Object { $_ -match '^(All tests successful|Files=|Result:)' }) -join ' ')
}
Invoke-Make 'install' @('installbare') 1800 | Out-Null

# ---------------------------------------------------------------------------
Write-Step 'Paket zusammenstellen'
Move-Item -LiteralPath $inst -Destination $package
# Alle Module bleiben erhalten. Entfernt werden nur Dokumentation (POD) sowie
# Hilfsprogramme und Dateien zum Entwickeln eigener C-Erweiterungen.
foreach ($d in 'lib\pods', 'lib\CORE') { Remove-Item -LiteralPath (Join-Path $package $d) -Recurse -Force }
Get-ChildItem -LiteralPath (Join-Path $package 'bin') -File |
    Where-Object { $_.Name -notmatch '^(perl|wperl)\.exe$' -and $_.Name -notmatch '^perl5\d+\.dll$' } | Remove-Item -Force
Get-ChildItem -LiteralPath $package -Recurse -File -Force |
    Where-Object { $_.Extension -in '.pod', '.a' -or $_.Name -eq '.packlist' } | Remove-Item -Force

$r = Invoke-Native -FilePath (Join-Path $package 'bin\perl.exe') -Environment $buildEnv -WorkingDirectory $buildDir `
    -Arguments @((Join-Path $PSScriptRoot 'lib\relocate-config.pl'), $package, $inst, $ccHome)
if ($r.ExitCode -ne 0 -or $r.StdOut.Trim() -ne 'OK') { throw "Perl laesst sich nicht verschiebbar machen: $($r.Output)" }

Write-FileManifest $package $manifest
foreach ($d in $srcRoot, $tools) { Remove-Item -LiteralPath $d -Recurse -Force }
$size = (Get-ChildItem -LiteralPath $package -Recurse -File | Measure-Object Length -Sum).Sum
Write-Ok ("Paket: {0} ({1:0.0} MB)" -f $package, ($size / 1MB))
Write-Output ([pscustomobject]@{ PackageDir = $package; Manifest = $manifest })
