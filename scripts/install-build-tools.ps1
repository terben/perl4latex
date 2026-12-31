<#
.SYNOPSIS
    Installiert das Build-Werkzeug Inno Setup in der in config/upstream.json
    festgelegten Version - ohne Administratorrechte, nur fuer den aktuellen Benutzer.

.DESCRIPTION
    - Laedt den offiziellen Inno-Setup-Installer (GitHub-Release von jrsoftware).
    - Prueft die festgelegte SHA-256 UND die Authenticode-Signatur des Herstellers.
    - Installiert still nach %LOCALAPPDATA%\Programs\Inno Setup <Hauptversion>.
    Ist ISCC.exe in genau dieser Version bereits vorhanden, passiert nichts.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\install-build-tools.ps1
#>
[CmdletBinding()]
param(
    [string]$InstallDir
)

. "$PSScriptRoot\lib\common.ps1"

$cfg = (Get-UpstreamConfig).innoSetup
$major = $cfg.version.Split('.')[0]
if (-not $InstallDir) { $InstallDir = Join-Path $env:LOCALAPPDATA "Programs\Inno Setup $major" }
$iscc = Join-Path $InstallDir 'ISCC.exe'
# ISCC.exe traegt keine Versionsnummer in den Dateieigenschaften (0.0.0.0).
# Daher merken wir uns die installierte Version in einer kleinen Markierungsdatei.
$marker = Join-Path $InstallDir 'perl4latex-build-tools.version'

Write-Step "Inno Setup $($cfg.version) bereitstellen"
if ((Test-Path -LiteralPath $iscc) -and (Test-Path -LiteralPath $marker)) {
    $have = (Get-Content -LiteralPath $marker -TotalCount 1).Trim()
    if ($have -eq $cfg.version) {
        Write-Ok "Bereits installiert: $iscc ($have)"
        return
    }
    Write-Info "Gefundene Version $have weicht ab; installiere $($cfg.version)."
}

$dl = Join-Path (Get-RepoRoot) "work\downloads\$(Split-Path -Leaf $cfg.url)"
Get-VerifiedDownload -Urls @($cfg.url) -OutFile $dl -Sha256 $cfg.sha256

$sig = Get-AuthenticodeSignature -LiteralPath $dl
if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate -or $sig.SignerCertificate.Subject -notlike "*$($cfg.authenticodeSubjectContains)*") {
    throw "Authenticode-Signatur des Inno-Setup-Installers ungueltig oder unerwartet: Status=$($sig.Status), Signer=$($sig.SignerCertificate.Subject)"
}
Write-Ok "Authenticode-Signatur gueltig: $($sig.SignerCertificate.Subject)"

Write-Info "Installiere nach $InstallDir (ohne Administratorrechte) ..."
$log = Join-Path (Get-RepoRoot) 'work\innosetup-install.log'
$p = Start-Process -FilePath $dl -Wait -PassThru -ArgumentList @(
    '/CURRENTUSER', '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-',
    "/DIR=`"$InstallDir`"", "/LOG=`"$log`"")
if ($p.ExitCode -ne 0) { throw "Inno-Setup-Installation fehlgeschlagen (Exit-Code $($p.ExitCode)), Log: $log" }
if (-not (Test-Path -LiteralPath $iscc)) { throw "ISCC.exe nach der Installation nicht gefunden: $iscc (Log: $log)" }
Set-Content -LiteralPath $marker -Value $cfg.version -Encoding ASCII
Write-Ok "Installiert: $iscc (Inno Setup $($cfg.version))"
