<#
.SYNOPSIS
    Wartungswerkzeug: prueft, ob es eine neue TLPerl-Version gibt, und erzeugt die
    Werte fuer config\upstream.json (URL, Groesse, SHA-256, Perl-Version, ...).

.DESCRIPTION
    Dieses Skript ist bewusst vom Release-Build (build.ps1) getrennt. Es wird nur
    vom Projektbetreuer ausgefuehrt, wenn eine neue Upstream-Version festgelegt
    werden soll. Der Release-Build verwendet danach ausschliesslich die hier
    festgelegten, gepinnten Werte.

    Ablauf:
      1. Referenz: aktuellen TeX-Live-Netzwerkinstaller (tlnet) von EINEM festen
         Mirror laden, samt install-tl.zip.sha512 und .sha512.asc.
         GPG-Signatur mit gpgv und dem im Repository hinterlegten TeX-Live-Schluessel
         pruefen (Fingerabdruck aus config\upstream.json), dann SHA-512 pruefen.
      2. Kandidat (-Url): dauerhaft verfuegbare Datei (historic-Archiv) laden,
         von allen angegebenen Mirrors; alle Kopien muessen identisch sein.
         Liegen neben dem Kandidaten .sha512/.sha512.asc (z. B. tlnet-final),
         wird der Kandidat direkt signaturgeprueft.
      3. Kandidat untersuchen: Wurzelordner/Schnappschuss, TeX-Live-Version,
         Perl-Version, Architektur, Dateianzahl in tlpkg/tlperl.
      4. Authentizitaet: tlpkg/tlperl des Kandidaten muss dateiweise (SHA-256)
         identisch mit dem signaturgeprueften Archiv sein (direkt oder Referenz).
      5. Ergebnis anzeigen; mit -Write wird config\upstream.json aktualisiert.

.PARAMETER CheckOnly
    Nur pruefen, ob die aktuelle TeX-Live-Version eine andere Perl-Version
    enthaelt als die festgelegte. Aendert nichts.

.PARAMETER Url
    Dauerhafte URL des neuen Archivs, z. B.
    https://ftp.tu-chemnitz.de/pub/tug/historic/systems/texlive/2027/install-tl.zip
    Ohne Angabe: die URLs aus der aktuellen Konfiguration (erneute Pruefung).

.PARAMETER MirrorUrls
    Weitere URLs derselben Datei (werden ebenfalls geladen und verglichen).

.PARAMETER Write
    config\upstream.json aktualisieren (nur wenn die Authentizitaet bestaetigt wurde).

.PARAMETER AllowUnverified
    Notfalloption: auch ohne bestaetigte Authentizitaet schreiben. Das Ergebnis
    wird in der Konfiguration ausdruecklich als "NICHT verifiziert" vermerkt.

.EXAMPLE
    # Gibt es eine neue Perl-Version in TeX Live?
    powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly

.EXAMPLE
    # Neues Jahres-Release festlegen
    powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 `
        -Url https://ftp.tu-chemnitz.de/pub/tug/historic/systems/texlive/2027/install-tl.zip `
        -MirrorUrls https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2027/install-tl.zip -Write
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [string]$Url,
    [string[]]$MirrorUrls = @(),
    [switch]$Write,
    [switch]$AllowUnverified,
    [string]$GpgvPath
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
$configPath = Join-Path $root 'config\upstream.json'
$cfg = Get-UpstreamConfig
$tlperlSubdir = $cfg.texlive.tlperlSubdir
$work = New-CleanDirectory (Join-Path $root 'work\update')

# ---------------------------------------------------------------------------
function Find-Gpgv {
    if ($GpgvPath) { return $GpgvPath }
    $c = Get-Command gpgv.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    foreach ($p in @("$env:ProgramFiles\Git\usr\bin\gpgv.exe", "${env:ProgramFiles(x86)}\GnuPG\bin\gpgv.exe", "$env:ProgramFiles\GnuPG\bin\gpgv.exe")) {
        if ($p -and (Test-Path -LiteralPath $p)) { return $p }
    }
    return $null
}

# Wandelt einen ASCII-armierten OpenPGP-Schluessel in das Binaerformat (fuer gpgv --keyring).
function Convert-ArmoredKey([string]$AscPath, [string]$OutPath) {
    $lines = Get-Content -LiteralPath $AscPath
    $b64 = New-Object Text.StringBuilder
    $inBody = $false
    foreach ($l in $lines) {
        if ($l -match '^-----BEGIN PGP PUBLIC KEY BLOCK-----') { $inBody = $false; continue }
        if ($l -match '^-----END') { break }
        if (-not $inBody) { if ($l.Trim() -eq '') { $inBody = $true }; continue }
        if ($l.StartsWith('=')) { continue }   # CRC24-Pruefsumme
        [void]$b64.Append($l.Trim())
    }
    [IO.File]::WriteAllBytes($OutPath, [Convert]::FromBase64String($b64.ToString()))
}

# Prueft <file>.sha512.asc mit gpgv und dem festgelegten TeX-Live-Schluessel.
# Liefert $true nur bei gueltiger Signatur des erwarteten Primaerschluessels.
function Test-TeXLiveSignature([string]$Dir, [string]$Sha512Name, [string]$AscName) {
    $gpgv = Find-Gpgv
    if (-not $gpgv) { Write-Warning 'gpgv.exe nicht gefunden (z. B. aus Git for Windows). Signaturpruefung nicht moeglich.'; return $false }
    $keyring = Join-Path $Dir 'texlive-key.gpg'
    Convert-ArmoredKey (Join-Path $root $cfg.texliveSigningKey.file) $keyring
    # Relative Pfade + Arbeitsverzeichnis: vermeidet Pfadumwandlungsprobleme des
    # MSYS-gpgv aus Git for Windows.
    $r = Invoke-Native -FilePath $gpgv -WorkingDirectory $Dir -Arguments @('--status-fd', '1', '--keyring', './texlive-key.gpg', $AscName, $Sha512Name)
    $expectedFpr = $cfg.texliveSigningKey.fingerprint.ToUpperInvariant()
    $valid = $r.StdOut -split "`r?`n" | Where-Object { $_ -match '^\[GNUPG:\] VALIDSIG ' }
    foreach ($v in $valid) {
        $primary = ($v.Trim() -split '\s+')[-1].ToUpperInvariant()
        if ($primary -eq $expectedFpr) { Write-Ok "GPG-Signatur gueltig (Primaerschluessel $expectedFpr)"; return $true }
    }
    Write-Warning "GPG-Signatur NICHT gueltig fuer $Sha512Name :`n$($r.Output)"
    return $false
}

function Test-Sha512File([string]$File, [string]$Sha512File) {
    $expected = ((Get-Content -LiteralPath $Sha512File -TotalCount 1) -split '\s+')[0].ToLowerInvariant()
    $actual = Get-Sha512 $File
    if ($expected -ne $actual) { Write-Warning "SHA-512 stimmt nicht: $File"; return $false }
    Write-Ok "SHA-512 stimmt mit signierter Pruefsummendatei ueberein"
    return $true
}

# Laedt Datei + .sha512 + .sha512.asc aus demselben Verzeichnis und prueft beides.
function Get-SignedArchive([string]$FileUrl, [string]$Dir, [string]$LocalCopy) {
    New-Item -ItemType Directory -Force -Path $Dir | Out-Null
    $zip = Join-Path $Dir 'install-tl.zip'
    if ($LocalCopy) { Copy-Item -LiteralPath $LocalCopy -Destination $zip -Force }
    else { Invoke-Download -Url $FileUrl -OutFile $zip }
    try {
        Invoke-Download -Url "$FileUrl.sha512" -OutFile (Join-Path $Dir 'install-tl.zip.sha512') -Quiet
        Invoke-Download -Url "$FileUrl.sha512.asc" -OutFile (Join-Path $Dir 'install-tl.zip.sha512.asc') -Quiet
    } catch {
        Write-Info "Keine signierte Pruefsumme neben $FileUrl (bei historic-Release-Schnappschuessen normal)."
        return [pscustomobject]@{ Zip = $zip; Verified = $false; Note = 'keine .sha512/.sha512.asc verfuegbar' }
    }
    $ok = (Test-TeXLiveSignature $Dir 'install-tl.zip.sha512' 'install-tl.zip.sha512.asc') -and
          (Test-Sha512File $zip (Join-Path $Dir 'install-tl.zip.sha512'))
    return [pscustomobject]@{ Zip = $zip; Verified = $ok; Note = $(if ($ok) { 'GPG-Signatur + SHA-512 gueltig' } else { 'Signatur oder Pruefsumme ungueltig' }) }
}

# Untersucht ein install-tl.zip: Schnappschuss, Release, Perl-Version, Dateianzahl.
function Get-ArchiveInfo([string]$Zip, [string]$Dir) {
    $z = [IO.Compression.ZipFile]::OpenRead($Zip)
    try { $rootName = Get-ZipRootFolder $z } finally { $z.Dispose() }
    $snapshot = if ($rootName -match '^install-tl-(\d{8})$') { $Matches[1] } else { throw "Unerwarteter Wurzelordner '$rootName'" }
    $relFile = Join-Path $Dir 'release-texlive.txt'
    Expand-ZipFile -ZipPath $Zip -RelPath 'release-texlive.txt' -Destination $relFile
    $release = if ((Get-Content -LiteralPath $relFile -TotalCount 1) -match 'version (\d{4})') { $Matches[1] } else { throw 'TeX-Live-Version nicht ermittelbar' }
    $perlDir = Join-Path $Dir 'tlperl'
    if (Test-Path -LiteralPath $perlDir) { Remove-Item -LiteralPath $perlDir -Recurse -Force }
    $count = Expand-ZipSubtree -ZipPath $Zip -SubPath $tlperlSubdir -Destination $perlDir
    $r = Invoke-Native -FilePath (Join-Path $perlDir 'bin\perl.exe') -WorkingDirectory $Dir -Environment @{ PERL5LIB = ''; PERL5OPT = '' } `
        -Arguments @('-MConfig', '-e', 'print sprintf(q{%vd}, $^V), qq{\n}, $Config{archname}, qq{\n}')
    if ($r.ExitCode -ne 0) { throw "perl.exe aus dem Archiv laeuft nicht: $($r.Output)" }
    $l = @($r.StdOut -split "`r?`n")
    return [pscustomobject]@{ RootName = $rootName; Snapshot = $snapshot; Release = $release; PerlVersion = $l[0].Trim(); Archname = $l[1].Trim(); FileCount = $count }
}

# ===========================================================================
Write-Step '1. Referenz: aktueller TeX-Live-Netzwerkinstaller (GPG-signiert)'
$refBase = $cfg.texliveSigningKey.referenceMirror.TrimEnd('/')
Write-Info "Mirror: $refBase  (fester Mirror, damit Datei, .sha512 und .asc zusammenpassen)"
$ref = Get-SignedArchive "$refBase/install-tl.zip" (Join-Path $work 'reference')
if (-not $ref.Verified) { Write-Warning "Referenzarchiv nicht verifiziert: $($ref.Note)" }
$refInfo = Get-ArchiveInfo $ref.Zip (Join-Path $work 'reference')
Write-Info "Referenz: TeX Live $($refInfo.Release), $($refInfo.RootName), Perl $($refInfo.PerlVersion) ($($refInfo.Archname))"

if ($CheckOnly) {
    Write-Step 'Vergleich mit der festgelegten Version'
    Write-Info "Festgelegt: TeX Live $($cfg.texlive.release) ($($cfg.texlive.snapshot)), Perl $($cfg.texlive.expectedPerlVersion)"
    Write-Info "Aktuell:    TeX Live $($refInfo.Release) ($($refInfo.Snapshot)), Perl $($refInfo.PerlVersion)"
    if ($refInfo.PerlVersion -ne $cfg.texlive.expectedPerlVersion -or $refInfo.Release -ne $cfg.texlive.release) {
        Write-Host ''
        Write-Host '    NEUE VERSION VERFUEGBAR. Vorgehen: docs/MAINTENANCE.md, Abschnitt "Update".' -ForegroundColor Yellow
    } else {
        Write-Ok 'Keine neue Perl-Version in TeX Live.'
    }
    return
}

# ===========================================================================
Write-Step '2. Kandidat laden'
# @( ) aussen ist noetig: sonst macht PowerShell aus einer einzelnen URL einen Skalar.
$urls = @(if ($Url) { @($Url) + @($MirrorUrls) } else { @($cfg.texlive.urls) })
$candDir = Join-Path $work 'candidate'
New-Item -ItemType Directory -Force -Path $candDir | Out-Null
$hashes = @{}
$candidate = $null
$direct = $null
$i = 0
foreach ($u in $urls) {
    $i++
    $f = Join-Path $candDir "copy$i.zip"
    Write-Info "Lade: $u"
    Invoke-Download -Url $u -OutFile $f
    $hashes[$u] = Get-Sha256 $f
    Write-Info "  SHA-256 $($hashes[$u])"
    if (-not $candidate) { $candidate = $f }
}
if (@($hashes.Values | Sort-Object -Unique).Count -ne 1) { throw 'Die Mirrors liefern UNTERSCHIEDLICHE Dateien. Abbruch.' }
Write-Ok "Alle $($urls.Count) Quelle(n) liefern dieselbe Datei."

# Direkte Signatur neben dem Kandidaten (z. B. tlnet-final)?
try {
    $direct = Get-SignedArchive $urls[0] (Join-Path $work 'candidate-direct') $candidate
} catch { $direct = $null }

Write-Step '3. Kandidat untersuchen'
$info = Get-ArchiveInfo $candidate $candDir
$info | Format-List | Out-String | Write-Host

Write-Step '4. Authentizitaet pruefen'
$verifiedBy = $null
if ($direct -and $direct.Verified) {
    $verifiedBy = "Direkt: $($urls[0]).sha512.asc (GPG-Signatur des TeX-Live-Schluessels $($cfg.texliveSigningKey.fingerprint)) und SHA-512"
} elseif ($ref.Verified) {
    $a = Get-ZipSubtreeHashes $candidate $tlperlSubdir
    $b = Get-ZipSubtreeHashes $ref.Zip $tlperlSubdir
    $diff = @(@($a.Keys) + @($b.Keys) | Sort-Object -Unique | Where-Object { $a[$_] -ne $b[$_] })
    if ($diff.Count -eq 0) {
        $verifiedBy = "Inhalt von $tlperlSubdir ($($a.Count) Dateien) per SHA-256 dateiweise identisch mit $tlperlSubdir im GPG-signierten aktuellen tlnet-Installer (install-tl.zip.sha512.asc, Schluessel $($cfg.texliveSigningKey.fingerprint))"
    } else {
        Write-Warning "$($diff.Count) Dateien in $tlperlSubdir unterscheiden sich vom signierten Referenzarchiv (z. B. $($diff | Select-Object -First 3))."
        Write-Warning 'Das ist normal, wenn TeX Live TLPerl seit dem Schnappschuss aktualisiert hat. Dann einen Kandidaten waehlen, der dem aktuellen Stand entspricht, oder auf tlnet-final warten.'
    }
}
if ($verifiedBy) { Write-Ok $verifiedBy } else { Write-Warning 'Authentizitaet NICHT bestaetigt.' }

# ===========================================================================
$newTexlive = [ordered]@{
    release             = $info.Release
    snapshot            = $info.Snapshot
    description         = "TeX Live $($info.Release), Netzwerkinstaller install-tl.zip ($($info.RootName))"
    archiveFileName     = "install-tl-$($info.Release)-$($info.Snapshot).zip"
    urls                = @($urls)
    size                = (Get-Item -LiteralPath $candidate).Length
    sha256              = $hashes[$urls[0]]
    tlperlSubdir        = $tlperlSubdir
    expectedFileCount   = $info.FileCount
    expectedPerlVersion = $info.PerlVersion
    expectedArchname    = $info.Archname
    verification        = [ordered]@{
        method           = $(if ($verifiedBy) { $verifiedBy } else { 'NICHT verifiziert - nur SHA-256 beim ersten Download festgehalten (Trust on first use)' })
        referenceArchive = "$refBase/install-tl.zip ($($refInfo.RootName))"
        verifiedOn       = (Get-Date -Format 'yyyy-MM-dd')
    }
}

Write-Step '5. Ergebnis'
Write-Host ([pscustomobject]@{ texlive = $newTexlive } | ConvertTo-Json -Depth 5)

if (-not $Write) {
    Write-Info ''
    Write-Info 'Nichts geschrieben. Mit -Write wird config\upstream.json aktualisiert.'
    return
}
if (-not $verifiedBy -and -not $AllowUnverified) {
    throw 'Authentizitaet nicht bestaetigt - config\upstream.json wird NICHT geaendert. (Notfalls -AllowUnverified, siehe docs/MAINTENANCE.md.)'
}
$json = Read-JsonFile $configPath
$json.texlive = [pscustomobject]$newTexlive
$text = ($json | ConvertTo-Json -Depth 10)
[IO.File]::WriteAllText($configPath, $text + "`n", (New-Object Text.UTF8Encoding $false))
Write-Ok "config\upstream.json aktualisiert. Naechste Schritte: docs/MAINTENANCE.md, Abschnitt 'Update'."
