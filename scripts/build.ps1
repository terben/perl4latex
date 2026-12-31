<#
.SYNOPSIS
    Baut den Perl4LaTeX-Installer vollstaendig: Perl kompilieren und pruefen,
    Inno-Setup-Kompilierung, SHA-256-Pruefsumme.

.DESCRIPTION
    Schritte:
      1. scripts\stage-perl.ps1  (ruft build-perl.ps1 auf: Download, Pruefsummen,
         Kompilieren; danach Pruefung von Version, DLLs, Modulen und Lizenzdateien)
      2. README.txt und Perl4LaTeX-Installer.json fuer die Installation erzeugen
      3. Installer mit Inno Setup (ISCC.exe) kompilieren
      4. SHA-256-Pruefsumme des Installers schreiben

    Ergebnis in dist\:
      Perl4LaTeX-Setup-<Projektversion>-perl<Perlversion>-x64.exe
      Perl4LaTeX-Setup-<...>.exe.sha256

.PARAMETER SkipStage
    Vorhandenes work\stage wiederverwenden (schneller beim Arbeiten am .iss).
    Fuer Release-Builds NICHT verwenden.

.PARAMETER VersionOverride
    Andere Installer-Version als in config\project.json (nur fuer Tests, z. B.
    um ein "altes" Installer-Paket fuer den Upgrade-Test zu bauen).

.PARAMETER SignToolCommand
    Optional: Befehl zum Signieren, an Inno Setup als SignTool uebergeben.
    $f steht fuer die zu signierende Datei, z. B.:
      'signtool.exe sign /fd sha256 /tr http://timestamp.example /td sha256 /a $f'
    Ohne diesen Parameter wird ein unsignierter Installer gebaut.

.PARAMETER ExpectedSigner
    Pflicht zusammen mit -SignToolCommand: Name, der im Zertifikat des Unterzeichners
    stehen muss. Der Build bricht ab, wenn die Signatur ungueltig ist oder nicht passt.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\build.ps1
#>
[CmdletBinding()]
param(
    [switch]$SkipStage,
    [string]$UpstreamConfig,
    [string]$OutputDir,
    [string]$VersionOverride,
    [string]$IsccPath,
    [string]$SignToolCommand,
    [string]$ExpectedSigner,
    [string]$StageDir
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
$project = Get-ProjectConfig
if ($SignToolCommand -and -not $ExpectedSigner) { throw '-SignToolCommand braucht -ExpectedSigner (Name des Unterzeichners im Zertifikat).' }
if (-not $OutputDir) { $OutputDir = Join-Path $root 'dist' }
if (-not $StageDir) { $StageDir = Join-Path $root 'work\stage' }

# ---------------------------------------------------------------------------
if ($SkipStage -and (Test-Path -LiteralPath (Join-Path $StageDir 'upstream-info.json'))) {
    Write-Step 'Perl-Build uebersprungen (-SkipStage), verwende vorhandenes Staging'
} else {
    $stageArgs = @{ StageDir = $StageDir }
    if ($UpstreamConfig) { $stageArgs.UpstreamConfig = $UpstreamConfig }
    & "$PSScriptRoot\stage-perl.ps1" @stageArgs | Out-Null
}
$info = Read-JsonFile (Join-Path $StageDir 'upstream-info.json')

# ---------------------------------------------------------------------------
Write-Step 'Versionen festlegen'
$version = if ($VersionOverride) { $VersionOverride } else { [string]$project.version }
if ($version -notmatch '^(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.-]+)?$') {
    throw "Ungueltige Installer-Version '$version' (erwartet: MAJOR.MINOR.PATCH, z. B. 1.2.0)."
}
$versionNumeric = "$($Matches[1]).$($Matches[2]).$($Matches[3]).0"
$guid = ([string]$project.appId).Trim('{', '}')
if ($guid -notmatch '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$') { throw "Ungueltige appId in config\project.json: $($project.appId)" }
$baseName = "$($project.appName)-Setup-$version-perl$($info.perlVersion)-$($project.architecture)"
Write-Info "Installer-Version: $version"
Write-Info "Perl-Version:      $($info.perlVersion)"
Write-Info "Compiler:          $($info.compiler)"
Write-Info "Dateiname:         $baseName.exe"

# ---------------------------------------------------------------------------
Write-Step 'Installationsbegleitdateien erzeugen'
$installInfo = [ordered]@{ installerVersion = $version }
foreach ($p in $info.PSObject.Properties) { $installInfo[$p.Name] = $p.Value }
[IO.File]::WriteAllText((Join-Path $StageDir 'Perl4LaTeX-Installer.json'), ($installInfo | ConvertTo-Json) + "`r`n", (New-Object Text.UTF8Encoding $false))

$readme = [IO.File]::ReadAllText((Join-Path $root 'installer\README-installed.txt'), [Text.Encoding]::UTF8)
$readme = $readme.Replace('@INSTALLER_VERSION@', $version).Replace('@PERL_VERSION@', $info.perlVersion).
    Replace('@COMPILER@', $info.compiler).Replace('@PROJECT_URL@', $project.projectUrl).
    Replace('@SOURCE_URL@', $info.perlSourceUrl).Replace('@SOURCE_SHA256@', $info.perlSourceSha256)
[IO.File]::WriteAllText((Join-Path $StageDir 'README.txt'), $readme, (New-Object Text.UTF8Encoding $true))

# Laengster relativer Pfad unterhalb des Installationsordners -> Pfadlaengen-Pruefung im Installer
$stageFull = (Resolve-Path -LiteralPath $StageDir).Path.TrimEnd('\')
$payload = foreach ($sub in 'licenses', 'perl') {
    $sub
    Get-ChildItem -LiteralPath (Join-Path $stageFull $sub) -Recurse -Force | ForEach-Object { $_.FullName.Substring($stageFull.Length + 1) }
}
[IO.File]::WriteAllLines((Join-Path $stageFull 'installed-files.txt'), [string[]]$payload, (New-Object Text.UTF8Encoding $true))
$maxRel = (Get-ChildItem -LiteralPath $stageFull -Recurse -File | ForEach-Object { $_.FullName.Length - $stageFull.Length - 1 } | Measure-Object -Maximum).Maximum
Write-Ok "Laengster relativer Pfad im Installationsordner: $maxRel Zeichen"

# ---------------------------------------------------------------------------
Write-Step 'Installer kompilieren (Inno Setup)'
# Inno-Setup-Version immer aus config\upstream.json (danach richtet sich
# install-build-tools.ps1), auch beim Bau mit einer anderen Upstream-Konfiguration.
$innoVersion = (Get-UpstreamConfig).innoSetup.version
$iscc = Find-Iscc $IsccPath (Join-Path $env:LOCALAPPDATA ("Programs\Inno Setup {0}\ISCC.exe" -f $innoVersion.Split('.')[0]))
Write-Info "ISCC: $iscc (festgelegte Version $innoVersion, wird beim Kompilieren geprueft)"
if (-not (Test-Path -LiteralPath $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null }
$OutputDir = (Resolve-Path -LiteralPath $OutputDir).Path.TrimEnd('\')
# Zuerst in einen eigenen Ordner bauen: Scheitert der Build, bleibt ein vorhandener
# (getesteter) Installer samt Pruefsumme erhalten.
$newDir = New-CleanDirectory (Join-Path $OutputDir ".neu-$([guid]::NewGuid().ToString('N').Substring(0, 8))")
$exe = Join-Path $newDir "$baseName.exe"
try {

$isccArgs = @(
    '/Q',
    "/DAppName=$($project.appName)",
    "/DAppGuid=$guid",
    "/DAppVersion=$version",
    "/DAppVersionNumeric=$versionNumeric",
    "/DAppPublisher=$($project.publisher)",
    "/DProjectUrl=$($project.projectUrl)",
    "/DPerlVersion=$($info.perlVersion)",
    "/DStageDir=$stageFull",
    "/DOutputDir=$newDir",
    "/DOutputBaseFilename=$baseName",
    "/DMaxRelPathLen=$maxRel",
    "/DInnoVersionRequired=$innoVersion"
)
if ($SignToolCommand) {
    $isccArgs += "/Sperl4latexsign=$SignToolCommand"
    $isccArgs += '/DSignToolName=perl4latexsign'
    Write-Info 'Signierung aktiviert (SignTool perl4latexsign).'
} else {
    Write-Info 'Keine Signierung (unsignierter Build).'
}
$isccArgs += (Join-Path $root 'installer\perl4latex.iss')

$r = Invoke-Native -FilePath $iscc -Arguments $isccArgs
if ($r.Output.Trim()) { Write-Host $r.Output }
if ($r.ExitCode -ne 0) { throw "Inno Setup meldet einen Fehler (Exit-Code $($r.ExitCode))." }
if (-not (Test-Path -LiteralPath $exe)) { throw "Installer wurde nicht erzeugt: $exe" }

# ---------------------------------------------------------------------------
Write-Step 'SHA-256-Pruefsumme erzeugen'
$hash = Get-Sha256 $exe
# Format kompatibel zu "sha256sum -c" und Get-FileHash-Vergleich
[IO.File]::WriteAllText("$exe.sha256", "$hash *$baseName.exe`n", (New-Object Text.UTF8Encoding $false))
if ($SignToolCommand) {
    $sig = Get-AuthenticodeSignature -LiteralPath $exe
    if ($sig.Status -ne 'Valid') { throw "Signatur des Installers ist nicht gueltig: $($sig.Status)" }
    if (-not $sig.SignerCertificate.Subject.Contains($ExpectedSigner)) { throw "Unerwarteter Unterzeichner: $($sig.SignerCertificate.Subject)" }
    Write-Ok "Signatur gueltig: $($sig.SignerCertificate.Subject)"
}
$final = Join-Path $OutputDir "$baseName.exe"
if (Test-Path -LiteralPath "$final.sha256") { Remove-Item -LiteralPath "$final.sha256" -Force }
Move-Item -LiteralPath $exe -Destination $final -Force
Move-Item -LiteralPath "$exe.sha256" -Destination "$final.sha256" -Force
$exe = $final
} finally { Remove-Item -LiteralPath $newDir -Recurse -Force -ErrorAction SilentlyContinue }

Write-Step 'Fertig'
Write-Ok "Installer: $exe"
Write-Ok "Groesse:   $([math]::Round((Get-Item -LiteralPath $exe).Length / 1MB, 1)) MB"
Write-Ok "SHA-256:   $hash"
Write-Output ([pscustomobject]@{ Installer = $exe; Sha256 = $hash; Version = $version; PerlVersion = $info.perlVersion })
