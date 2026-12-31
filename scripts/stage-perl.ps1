<#
.SYNOPSIS
    Prueft das mit build-perl.ps1 gebaute Perl und bereitet es zusammen mit den
    Lizenzdateien fuer den Installer vor ("Staging").

.DESCRIPTION
    1. Baut Perl mit build-perl.ps1 oder verwendet das vorhandene, passende Paket.
    2. Kopiert das Paket nach work\stage\perl, vergleicht alle Pruefsummen und
       ergaenzt die Zusatzmodule aus config/upstream.json (reines Perl von CPAN).
    3. Prueft Perl-Version, Architektur, Pflichtdateien und @INC.
    4. Prueft, dass nur DLLs benoetigt werden, die zu Windows gehoeren, und dass
       keine Ordner oder Benutzernamen des Build-Rechners enthalten sind.
    5. Prueft die von Latexmk benoetigten Module (config/required-perl-modules.txt).
    6. Stellt Lizenz- und Copyright-Dateien bereit.

    Ergebnis: work\stage\ (wird bei jedem Lauf vollstaendig neu erzeugt).

.PARAMETER PackageDir
    Vorhandenes Paket verwenden statt build-perl.ps1 aufzurufen (fuer Tests).
    Die Dateiliste files.sha256 muss neben dem Ordner liegen.

.PARAMETER UpstreamConfig
    Alternative Konfigurationsdatei (z. B. fuer Upgrade-Tests mit einem aelteren Perl).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\stage-perl.ps1
#>
[CmdletBinding()]
param(
    [string]$PackageDir,
    [string]$UpstreamConfig,
    [string]$WorkDir,
    [string]$StageDir,
    [string]$DownloadDir
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
if (-not $WorkDir) { $WorkDir = Join-Path $root 'work' }
if (-not $StageDir) { $StageDir = Join-Path $WorkDir 'stage' }
if (-not $DownloadDir) { $DownloadDir = Join-Path $WorkDir 'downloads' }
$cfg = Get-UpstreamConfig $UpstreamConfig

# ---------------------------------------------------------------------------
Write-Step "1/6 Perl-Paket bereitstellen (Perl $($cfg.perl.version))"
if ($PackageDir) {
    $package = (Resolve-Path -LiteralPath $PackageDir).Path
    $manifest = Join-Path (Split-Path -Parent $package) 'files.sha256'
    Write-Info "Verwende vorhandenes Paket: $package"
} else {
    $buildArgs = @{ WorkDir = $WorkDir; DownloadDir = $DownloadDir }
    if ($UpstreamConfig) { $buildArgs.UpstreamConfig = $UpstreamConfig }
    $built = & "$PSScriptRoot\build-perl.ps1" @buildArgs | Select-Object -Last 1
    $package = $built.PackageDir
    $manifest = $built.Manifest
}

# ---------------------------------------------------------------------------
Write-Step '2/6 In den Staging-Ordner kopieren und Dateien pruefen'
$StageDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StageDir)
$stageParent = [IO.DirectoryInfo]$StageDir
while ($stageParent) {
    if ($stageParent.Exists -and ($stageParent.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Staging-Pfad enthaelt eine Verknuepfung: $stageParent"
    }
    $stageParent = $stageParent.Parent
}
$stagePrefix = $StageDir.TrimEnd('\') + '\'
if ($StageDir -eq $root -or $root.StartsWith($stagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw "Repository oder uebergeordneter Ordner als Staging-Ziel: $StageDir"
}
$marker = Join-Path $StageDir '.perl4latex-stage'
if ((Test-Path -LiteralPath $StageDir) -and (Get-ChildItem -LiteralPath $StageDir -Force)) {
    if (-not [IO.File]::Exists($marker) -or [IO.File]::ReadAllText($marker) -ine $StageDir) {
        throw "Belegter Ordner ohne passende Staging-Markierung: $StageDir. Bitte ein neues Ziel verwenden."
    }
    # PowerShell 5.1 darf beim rekursiven Loeschen keinen Junctions folgen.
    $pending = New-Object 'Collections.Generic.Stack[string]'
    $pending.Push($StageDir)
    while ($pending.Count) {
        foreach ($item in (Get-ChildItem -LiteralPath $pending.Pop() -Force)) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Verknuepfung im Staging: $item" }
            if ($item.PSIsContainer) { $pending.Push($item.FullName) }
        }
    }
}
$StageDir = New-CleanDirectory $StageDir
[IO.File]::WriteAllText($marker, $StageDir)
$perlDir = Join-Path $StageDir 'perl'
Copy-Item -LiteralPath $package -Destination $perlDir -Recurse -Force
$problem = Test-FileManifest $perlDir $manifest
if ($problem) { throw "Das Perl-Paket entspricht nicht seiner Dateiliste: $problem. Mit build-perl.ps1 -Force neu bauen." }

# Zusatzmodule: nur reines Perl (Ordner lib\), daher ohne Kompilieren.
foreach ($m in @($cfg.modules)) {
    $archive = Join-Path $DownloadDir $m.archiveFileName
    Get-VerifiedDownload -Urls $m.urls -OutFile $archive -Sha256 $m.sha256 -Size $m.size
    $tmp = New-CleanDirectory (Join-Path $WorkDir "module-$([guid]::NewGuid().ToString('N'))")
    $r = Invoke-Native -FilePath (Join-Path $env:SystemRoot 'System32\tar.exe') -Arguments @('-xf', $archive, '-C', $tmp, '--strip-components=1')
    if ($r.ExitCode -ne 0) { throw "Modul $($m.name) laesst sich nicht entpacken: $($r.Output)" }
    if (Get-ChildItem -LiteralPath $tmp -Recurse -File -Filter *.xs) { throw "Modul $($m.name) muesste kompiliert werden (.xs-Datei). Das wird nicht unterstuetzt." }
    $siteLib = Join-Path $perlDir 'site\lib'
    New-Item -ItemType Directory -Force -Path $siteLib | Out-Null
    Copy-Item -Path (Join-Path $tmp 'lib\*') -Destination $siteLib -Recurse -Force
    Remove-Item -LiteralPath $tmp -Recurse -Force
    Write-Ok "Zusatzmodul $($m.name) $($m.version)"
}
# Perls Installationsschritt markiert Dateien als schreibgeschuetzt. Das wuerde beim
# Aktualisieren und Loeschen stoeren.
Get-ChildItem -LiteralPath $perlDir -Recurse -File -Force | ForEach-Object { $_.IsReadOnly = $false }
$count = @(Get-ChildItem -LiteralPath $perlDir -Recurse -File -Force).Count
Write-Ok "Alle SHA-256-Pruefsummen stimmen; $count Dateien insgesamt"

# ---------------------------------------------------------------------------
Write-Step '3/6 Perl-Version und Pflichtdateien pruefen'
# Vor dem ersten Start: Die Perl-DLL muss im eigenen bin-Ordner liegen. Sonst
# laedt Windows ueber den PATH eventuell die DLL eines anderen Perl (z. B.
# Strawberry Perl gleicher Version), und die Pruefung liefe mit fremden Dateien.
$parts = ([string]$cfg.perl.version).Split('.')
$requiredFiles = @('bin\perl.exe', "bin\perl$($parts[0])$($parts[1]).dll", 'lib\Config.pm', 'lib\Config_heavy.pl', 'lib\strict.pm')
foreach ($f in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $perlDir $f))) { throw "Pflichtdatei fehlt: perl\$f" }
}
$perlExe = Join-Path $perlDir 'bin\perl.exe'

# Saubere Umgebung: fremde Perl-Variablen und fremde Programmordner duerfen das
# Ergebnis nicht beeinflussen. PATH enthaelt nur den eigenen bin-Ordner und Windows.
$cleanEnv = @{ PERL5LIB = $null; PERLLIB = $null; PERL5OPT = $null; PERL5DB = $null
               PATH = "$(Join-Path $perlDir 'bin');$env:SystemRoot\System32;$env:SystemRoot" }
$tempCwd = (New-Item -ItemType Directory -Path (Join-Path $WorkDir ([guid]::NewGuid().ToString())) -Force).FullName

$r = Invoke-Native -FilePath $perlExe -WorkingDirectory $tempCwd -Environment $cleanEnv -Arguments @(
    '-MConfig', '-e', 'print join(qq{\n}, sprintf(q{%vd}, $^V), $Config{archname}, @INC, $Config{privlibexp}, $Config{installprefix}), qq{\n}')
if ($r.ExitCode -ne 0) { throw "perl.exe laesst sich nicht ausfuehren (Exit-Code $($r.ExitCode)):`n$($r.Output)" }
$lines = @($r.StdOut -split "`r?`n" | Where-Object { $_ -ne '' })
$perlVersion = $lines[0]
$archname = $lines[1]
Write-Info "Perl-Version: $perlVersion"
Write-Info "Architektur:  $archname"
if ($perlVersion -ne $cfg.perl.version) {
    throw "Perl-Version $perlVersion entspricht nicht der Konfiguration ($($cfg.perl.version))."
}
if ($archname -ne $cfg.perl.expectedArchname) {
    throw "Perl-Architektur $archname entspricht nicht der Konfiguration ($($cfg.perl.expectedArchname))."
}
foreach ($p in $lines[2..($lines.Count - 1)]) {
    if (-not (Test-PathInside $p $perlDir)) {
        throw "Perl verwendet einen Pfad ausserhalb des eigenen Ordners: $p"
    }
}
Write-Ok 'Version, Architektur und Pflichtdateien wie erwartet; Perl verwendet nur den eigenen Ordner'

# ---------------------------------------------------------------------------
Write-Step '4/6 DLL-Abhaengigkeiten und Build-Spuren pruefen'
$r = Invoke-Native -FilePath $perlExe -WorkingDirectory $tempCwd -Environment $cleanEnv -Arguments @((Join-Path $PSScriptRoot 'lib\check-imports.pl'), $perlDir)
if ($r.ExitCode -ne 0 -or $r.StdOut -notmatch '^ALL-OK (\d+)') {
    throw "Es werden DLLs benoetigt, die nicht zu Windows gehoeren:`n$($r.Output)"
}
Write-Ok "$($Matches[1]) Programme/Module benoetigen nur DLLs, die zu Windows gehoeren"

# Der Ordnername perl-build\<Version>-<Kennung> kommt in allen Build-Pfaden vor.
$traces = @('perl-build\', 'perl-build/', 'toolchain\', 'toolchain/', $env:COMPUTERNAME) | Where-Object { $_ }
$latin1 = [Text.Encoding]::GetEncoding(28591)
foreach ($f in (Get-ChildItem -LiteralPath $perlDir -Recurse -File | Where-Object { $_.Name -like 'Config*' -or $_.Extension -in '.exe', '.dll' })) {
    $text = $latin1.GetString([IO.File]::ReadAllBytes($f.FullName))
    foreach ($t in $traces) {
        if ($text.IndexOf($t, [StringComparison]::OrdinalIgnoreCase) -ge 0) { throw "Spur des Build-Rechners ('$t') in $($f.Name)" }
    }
}
Write-Ok 'Keine Ordner- oder Rechnernamen des Build-Rechners enthalten'

# ---------------------------------------------------------------------------
Write-Step '5/6 Module pruefen'
$modulesFile = Join-Path $root 'config\required-perl-modules.txt'
$modules = @(Get-Content -LiteralPath $modulesFile -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
$checkScript = @'
my @missing;
for my $m (@ARGV) {
    (my $file = "$m.pm") =~ s{::}{/}g;
    eval { require $file; 1 } or push @missing, $m;
}
require Encode;
push @missing, 'Encode(cp1252)' unless Encode::find_encoding('cp1252');
push @missing, 'Encode(UTF-8)'  unless Encode::find_encoding('UTF-8');
print @missing ? "MISSING: @missing\n" : "ALL-OK\n";
'@
$r = Invoke-Native -FilePath $perlExe -WorkingDirectory $tempCwd -Environment $cleanEnv -Arguments (@('-e', $checkScript) + $modules)
if ($r.ExitCode -ne 0 -or $r.StdOut.Trim() -ne 'ALL-OK') {
    throw "Modulpruefung fehlgeschlagen (Exit-Code $($r.ExitCode)):`n$($r.Output)"
}
Write-Ok "$($modules.Count) Pflichtmodule ladbar (inkl. Codepage-Konvertierung cp1252/UTF-8)"
Remove-Item -LiteralPath $tempCwd -Recurse -Force

# ---------------------------------------------------------------------------
Write-Step '6/6 Lizenz- und Copyright-Dateien bereitstellen'
$licDir = Join-Path $StageDir 'licenses'
Copy-Item -LiteralPath (Join-Path $root 'licenses') -Destination $licDir -Recurse
Copy-Item -LiteralPath (Join-Path $root 'LICENSE') -Destination (Join-Path $licDir 'INSTALLER-LICENSE.txt')
Get-ChildItem -LiteralPath $licDir -Recurse -File -Force | ForEach-Object { $_.IsReadOnly = $false }
# THIRD-PARTY-NOTICES.md nennt die Versionen aus config\upstream.json. Hier pruefen, dass
# sie dort stehen, und bei einer anderen Konfiguration (Upgrade-Test) durch deren Werte ersetzen.
$noticesFile = Join-Path $licDir 'THIRD-PARTY-NOTICES.md'
$notices = [IO.File]::ReadAllText($noticesFile, [Text.Encoding]::UTF8)
$main = Get-UpstreamConfig
$pairs = @(,@("Perl $($main.perl.version)", "Perl $($cfg.perl.version)")) + @(,@(@($main.perl.urls)[0], @($cfg.perl.urls)[0])) +
    @(,@($main.perl.sha256, $cfg.perl.sha256)) + @(,@("GCC $($main.compiler.version)", "GCC $($cfg.compiler.version)"))
foreach ($m in @($main.modules)) {
    $active = @($cfg.modules | Where-Object { $_.name -eq $m.name })
    if ($active.Count -ne 1) { throw "Zusatzmodul $($m.name) fehlt in der Konfiguration." }
    $pairs += ,@("$($m.name) $($m.version)", "$($m.name) $($active[0].version)")
}
foreach ($p in $pairs) {
    if (-not $notices.Contains($p[0])) { throw "licenses\THIRD-PARTY-NOTICES.md nennt nicht '$($p[0])'. Datei an config\upstream.json anpassen." }
    $notices = $notices.Replace($p[0], $p[1])
}
[IO.File]::WriteAllText($noticesFile, $notices, (New-Object Text.UTF8Encoding $false))
foreach ($f in Get-RequiredLicenseFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $licDir $f))) { throw "Lizenzdatei fehlt: licenses\$f" }
}
Write-Ok "Lizenzdateien in $licDir"

# Angaben fuer build.ps1. build.ps1 ergaenzt die Installer-Version und schreibt
# daraus Perl4LaTeX-Installer.json (wird mitinstalliert und dient dem Installer als
# Kennzeichen "dieser Ordner gehoert zu Perl4LaTeX") und README.txt.
$buildInfo = [ordered]@{
    perlVersion      = $perlVersion
    perlArchname     = $archname
    perlSourceUrl    = @($cfg.perl.urls)[0]
    perlSourceSha256 = $cfg.perl.sha256
    compiler         = $cfg.compiler.name
    compilerSha256   = $cfg.compiler.sha256
    modules          = @($cfg.modules | Where-Object { $_ } | ForEach-Object { "$($_.name) $($_.version)" })
    perlFileCount    = $count
}
[IO.File]::WriteAllText((Join-Path $StageDir 'upstream-info.json'), ($buildInfo | ConvertTo-Json) + "`r`n", (New-Object Text.UTF8Encoding $false))

Write-Step 'Fertig'
Write-Ok "Staging-Verzeichnis: $StageDir"
Write-Output ([pscustomobject]$buildInfo)
