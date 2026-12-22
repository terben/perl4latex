<#
.SYNOPSIS
    NUR FUER DIE TESTUMGEBUNG (CI): installiert MiKTeX benutzerbezogen, damit die
    Latexmk-/LaTeX-Tests laufen koennen. MiKTeX ist KEIN Bestandteil des
    TLPerl-Installers.

.DESCRIPTION
    - Ermittelt den neuesten "basic-miktex-*-x64.exe" im offiziellen CTAN-Verzeichnis.
    - Prueft die Authenticode-Signatur (muss gueltig sein).
    - Installiert unbeaufsichtigt nur fuer den aktuellen Benutzer (--private).
    - Aktiviert die automatische Paketinstallation (sonst wuerden Dialoge die
      Tests blockieren) und aktualisiert MiKTeX.
#>
[CmdletBinding()]
param(
    [string]$Mirror = 'https://mirror.ctan.org/systems/win32/miktex/setup/windows-x64/'
)

. "$PSScriptRoot\..\..\scripts\lib\common.ps1"

Write-Step 'MiKTeX-Setup ermitteln'
$listing = Join-Path (Get-RepoRoot) 'work\miktex-listing.html'
Invoke-Download -Url $Mirror -OutFile $listing
$names = [regex]::Matches([IO.File]::ReadAllText($listing), 'basic-miktex-(\d+)\.(\d+)-x64\.exe') |
    Sort-Object { [int]$_.Groups[1].Value }, { [int]$_.Groups[2].Value } | ForEach-Object Value
$name = @($names)[-1]
if (-not $name) { throw "Kein basic-miktex-*-x64.exe unter $Mirror gefunden." }
Write-Info "Neueste Version: $name"

$setup = Join-Path (Get-RepoRoot) "work\downloads\$name"
Invoke-Download -Url ($Mirror.TrimEnd('/') + '/' + $name) -OutFile $setup
$sig = Get-AuthenticodeSignature -LiteralPath $setup
if ($sig.Status -ne 'Valid') { throw "Authenticode-Signatur des MiKTeX-Setups ungueltig: $($sig.Status)" }
Write-Ok "Signatur gueltig: $($sig.SignerCertificate.Subject)"

Write-Step 'MiKTeX installieren (nur aktueller Benutzer)'
$p = Start-Process -FilePath $setup -ArgumentList @('--unattended', '--private') -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "MiKTeX-Setup fehlgeschlagen (Exit-Code $($p.ExitCode))" }

$bin = Join-Path $env:LOCALAPPDATA 'Programs\MiKTeX\miktex\bin\x64'
if (-not (Test-Path -LiteralPath (Join-Path $bin 'miktex.exe'))) { throw "MiKTeX nicht gefunden in $bin" }
$env:Path = "$bin;$env:Path"
# Die Tests lesen den PATH aus der Registry (wie ein neu gestartetes Programm).
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not (($userPath -split ';') | Where-Object { $_.TrimEnd('\') -ieq $bin })) {
    throw "MiKTeX-Setup hat $bin nicht in den Benutzer-PATH eingetragen (Benutzer-PATH: $userPath)."
}
& (Join-Path $bin 'initexmf.exe') --set-config-value='[MPM]AutoInstall=1'
& (Join-Path $bin 'miktex.exe') packages update-package-database
& (Join-Path $bin 'miktex.exe') packages update
& (Join-Path $bin 'miktex.exe') --version
Write-Ok 'MiKTeX bereit.'
