<#
.SYNOPSIS
    Beschafft die in config/upstream.json festgelegte TLPerl-Version und bereitet
    sie fuer den Installer vor ("Staging").

.DESCRIPTION
    1. Laedt den TeX-Live-Netzwerkinstaller (install-tl.zip) von den in der
       Konfiguration hinterlegten URLs (oder verwendet -ArchivePath).
    2. Prueft Groesse und SHA-256 gegen die festgelegten Werte. Bei Abweichung
       wird abgebrochen - es gibt keine Option, das zu ueberspringen.
    3. Extrahiert ausschliesslich tlpkg/tlperl (sowie LICENSE.TL).
    4. Ermittelt Perl-Version und Architektur und vergleicht sie mit der Konfiguration.
    5. Prueft Vollstaendigkeit: Dateianzahl, Pflichtdateien, Pflichtmodule
       (config/required-perl-modules.txt), @INC-Verhalten.
    6. Stellt Lizenz- und Copyright-Dateien bereit.

    Ergebnis: work\stage\ (wird bei jedem Lauf vollstaendig neu erzeugt).

.PARAMETER ArchivePath
    Lokale Kopie des Upstream-Archivs verwenden statt herunterzuladen.
    Die SHA-256-Pruefung findet trotzdem statt.

.PARAMETER UpstreamConfig
    Alternative Konfigurationsdatei (z. B. fuer Upgrade-Tests mit einer aelteren Version).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\fetch-tlperl.ps1
#>
[CmdletBinding()]
param(
    [string]$ArchivePath,
    [string]$UpstreamConfig,
    [string]$WorkDir,
    [string]$StageDir
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
if (-not $WorkDir) { $WorkDir = Join-Path $root 'work' }
if (-not $StageDir) { $StageDir = Join-Path $WorkDir 'stage' }
$cfg = Get-UpstreamConfig $UpstreamConfig
$tl = $cfg.texlive

# ---------------------------------------------------------------------------
Write-Step "1/6 Upstream-Archiv beschaffen (TeX Live $($tl.release), Schnappschuss $($tl.snapshot))"
if ($ArchivePath) {
    $archive = (Resolve-Path -LiteralPath $ArchivePath).Path
    Write-Info "Verwende lokale Datei: $archive"
} else {
    $archive = Join-Path $WorkDir "downloads\$($tl.archiveFileName)"
    Get-VerifiedDownload -Urls $tl.urls -OutFile $archive -Sha256 $tl.sha256 -Size $tl.size
}

# ---------------------------------------------------------------------------
Write-Step '2/6 Integritaet pruefen'
$actualSize = (Get-Item -LiteralPath $archive).Length
if ($tl.size -and $actualSize -ne [long]$tl.size) {
    throw "Archiv hat die falsche Groesse: $actualSize Bytes (erwartet $($tl.size)). Datei beschaedigt oder falsche Version."
}
$actualSha = Get-Sha256 $archive
if ($actualSha -ne $tl.sha256.ToLowerInvariant()) {
    throw "SHA-256 des Archivs stimmt nicht.`n  erwartet: $($tl.sha256)`n  erhalten: $actualSha`nDatei beschaedigt, manipuliert oder falsche Version. Abbruch."
}
Write-Ok "Groesse $actualSize Bytes, SHA-256 $actualSha"
Write-Info 'Hinweis: Die SHA-256 ist im Repository festgelegt. Wie die Authentizitaet bei der Festlegung geprueft wurde,'
Write-Info "steht in config/upstream.json unter texlive.verification ($($tl.verification.verifiedOn))."

# ---------------------------------------------------------------------------
Write-Step "3/6 Nur '$($tl.tlperlSubdir)' extrahieren"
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
$marker = Join-Path $StageDir '.tlperl-stage'
if ((Test-Path -LiteralPath $StageDir) -and (Get-ChildItem -LiteralPath $StageDir -Force)) {
    if (-not [IO.File]::Exists($marker) -or [IO.File]::ReadAllText($marker) -cne $StageDir) {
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
$count = Expand-ZipSubtree -ZipPath $archive -SubPath $tl.tlperlSubdir -Destination $perlDir
Write-Ok "$count Dateien extrahiert nach $perlDir"
if ($tl.expectedFileCount -and $count -ne [int]$tl.expectedFileCount) {
    throw "Unerwartete Dateianzahl in $($tl.tlperlSubdir): $count (erwartet $($tl.expectedFileCount)). Archiv unvollstaendig oder Upstream-Struktur geaendert - siehe docs/MAINTENANCE.md."
}

# ---------------------------------------------------------------------------
Write-Step '4/6 Perl-Version ermitteln'
$perlExe = Join-Path $perlDir 'bin\perl.exe'
if (-not (Test-Path -LiteralPath $perlExe)) { throw "perl.exe fehlt: $perlExe" }

# Vor dem ersten Start: Die Perl-DLL muss im eigenen bin-Ordner liegen. Sonst
# laedt Windows ueber den PATH eventuell die DLL eines anderen Perl (z. B.
# Strawberry Perl gleicher Version), und die Pruefung liefe mit fremden Dateien.
$ownDll = @(Get-ChildItem -LiteralPath (Join-Path $perlDir 'bin') -Filter 'perl5*.dll' -File)
if ($ownDll.Count -ne 1) { throw "Pflichtdatei fehlt: perl\bin\perl5xx.dll (gefunden: $($ownDll.Count))" }

# Saubere Umgebung: fremde Perl-Variablen und fremde Programmordner duerfen das
# Ergebnis nicht beeinflussen. PATH enthaelt nur den eigenen bin-Ordner und Windows.
$cleanEnv = @{ PERL5LIB = ''; PERLLIB = ''; PERL5OPT = ''; PERL5DB = ''
               PATH = "$(Join-Path $perlDir 'bin');$env:SystemRoot\System32;$env:SystemRoot" }
$tempCwd = (New-Item -ItemType Directory -Path (Join-Path $WorkDir ([guid]::NewGuid().ToString())) -Force).FullName

$r = Invoke-Native -FilePath $perlExe -WorkingDirectory $tempCwd -Environment $cleanEnv -Arguments @(
    '-MConfig', '-e', 'print join(qq{\n}, sprintf(q{%vd}, $^V), $Config{archname}, @INC), qq{\n}')
if ($r.ExitCode -ne 0) { throw "perl.exe laesst sich nicht ausfuehren (Exit-Code $($r.ExitCode)):`n$($r.Output)" }
$lines = @($r.StdOut -split "`r?`n" | Where-Object { $_ -ne '' })
$perlVersion = $lines[0]
$archname = $lines[1]
$inc = $lines[2..($lines.Count - 1)]
Write-Info "Perl-Version: $perlVersion"
Write-Info "Architektur:  $archname"
if ($perlVersion -ne $tl.expectedPerlVersion) {
    throw "Perl-Version $perlVersion entspricht nicht der Konfiguration ($($tl.expectedPerlVersion))."
}
if ($tl.expectedArchname -and $archname -ne $tl.expectedArchname) {
    throw "Perl-Architektur $archname entspricht nicht der Konfiguration ($($tl.expectedArchname))."
}
$perlDirFwd = ($perlDir -replace '\\', '/')
foreach ($p in $inc) {
    if (-not $p.StartsWith($perlDirFwd, [StringComparison]::OrdinalIgnoreCase)) {
        throw "@INC enthaelt einen Pfad ausserhalb der TLPerl-Umgebung: $p"
    }
}
Write-Ok "Version und Architektur wie erwartet; @INC zeigt nur in die TLPerl-Umgebung ($($inc.Count) Eintraege)"

# ---------------------------------------------------------------------------
Write-Step '5/6 Vollstaendigkeit pruefen'
$parts = $perlVersion.Split('.')
$dllName = "perl$($parts[0])$($parts[1]).dll"     # 5.42.0 -> perl542.dll
$requiredFiles = @(
    'bin\perl.exe', "bin\$dllName", 'bin\vcruntime140.dll', 'bin\vcruntime140_1.dll',
    'lib\Config.pm', 'lib\strict.pm'
)
foreach ($f in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $perlDir $f))) { throw "Pflichtdatei fehlt: perl\$f" }
}
Write-Ok "Pflichtdateien vorhanden: $($requiredFiles -join ', ')"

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
New-Item -ItemType Directory -Path (Join-Path $licDir 'texlive') -Force | Out-Null
Expand-ZipFile -ZipPath $archive -RelPath 'LICENSE.TL' -Destination (Join-Path $licDir 'texlive\LICENSE.TL')
# README.TEXLIVE (Herkunft/Quellen von TLPerl) gibt es erst ab TeX Live 2026.
$tlReadme = Join-Path $perlDir 'README.TEXLIVE'
if (Test-Path -LiteralPath $tlReadme) { Copy-Item -LiteralPath $tlReadme -Destination (Join-Path $licDir 'texlive\README.TEXLIVE') }
Copy-Item -LiteralPath (Join-Path $root 'LICENSE') -Destination (Join-Path $licDir 'INSTALLER-LICENSE.txt')
foreach ($f in @('perl\Artistic', 'perl\Copying', 'perl\README-LICENSING.txt', 'mozilla-ca\MPL-2.0.txt', 'texlive\LICENSE.TL', 'THIRD-PARTY-NOTICES.md')) {
    if (-not (Test-Path -LiteralPath (Join-Path $licDir $f))) { throw "Lizenzdatei fehlt: licenses\$f" }
}
Write-Ok "Lizenzdateien in $licDir"

# Upstream-Informationen fuer build.ps1. build.ps1 ergaenzt die Installer-Version
# und schreibt daraus TLPerl-Installer.json (wird mitinstalliert und dient dem
# Installer als Kennzeichen "dieser Ordner gehoert zu TLPerl") und README.txt.
$buildInfo = [ordered]@{
    perlVersion        = $perlVersion
    perlArchname       = $archname
    texliveRelease     = $tl.release
    texliveSnapshot    = $tl.snapshot
    upstreamArchive    = $tl.archiveFileName
    upstreamUrl        = @($tl.urls)[0]
    upstreamSha256     = $actualSha
    tlperlFileCount    = $count
}
$buildInfoJson = $buildInfo | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $StageDir 'upstream-info.json'), $buildInfoJson + "`r`n", (New-Object Text.UTF8Encoding $false))

Write-Step 'Fertig'
Write-Ok "Staging-Verzeichnis: $StageDir"
Write-Output ([pscustomobject]$buildInfo)
