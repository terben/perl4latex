<#
.SYNOPSIS
    NUR FUER DIE TESTUMGEBUNG (CI): installiert MiKTeX benutzerbezogen, damit die
    Latexmk-/LaTeX-Tests laufen koennen. MiKTeX ist KEIN Bestandteil des
    Perl4LaTeX-Installers.

.DESCRIPTION
    - Laedt das in tests\ci\miktex.json festgelegte MiKTeX-Setup.
    - Prueft Groesse und SHA-256. Das MiKTeX-Setup ist nicht Authenticode-
      signiert; die SHA-256 stammt von der offiziellen Downloadseite
      https://miktex.org/download.
    - Installiert unbeaufsichtigt nur fuer den aktuellen Benutzer (--private).
    - Aktiviert die automatische Paketinstallation (sonst wuerden Dialoge die
      Tests blockieren) und aktualisiert MiKTeX auf den aktuellen Paketstand.
#>
[CmdletBinding()]
param()

. "$PSScriptRoot\..\..\scripts\lib\common.ps1"

$cfg = Read-JsonFile (Join-Path $PSScriptRoot 'miktex.json')

Write-Step "MiKTeX-Setup $($cfg.version) beschaffen"
$setup = Join-Path (Get-RepoRoot) "work\downloads\$($cfg.fileName)"
Get-VerifiedDownload -Urls $cfg.urls -OutFile $setup -Sha256 $cfg.sha256 -Size $cfg.size
Write-Info "SHA-256-Quelle: $($cfg.sha256Source)"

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
if ($LASTEXITCODE -ne 0) { throw "MiKTeX (--set-config-value=[MPM]AutoInstall=1): Exit-Code $LASTEXITCODE" }
& (Join-Path $bin 'miktex.exe') packages update-package-database
if ($LASTEXITCODE -ne 0) { throw "MiKTeX (packages update-package-database): Exit-Code $LASTEXITCODE" }
& (Join-Path $bin 'miktex.exe') packages update
if ($LASTEXITCODE -ne 0) { throw "MiKTeX (packages update): Exit-Code $LASTEXITCODE" }
& (Join-Path $bin 'miktex.exe') --version
if ($LASTEXITCODE -ne 0) { throw "MiKTeX (--version): Exit-Code $LASTEXITCODE" }
Write-Ok 'MiKTeX bereit.'
