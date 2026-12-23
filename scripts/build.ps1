<#
.SYNOPSIS
    Baut den TLPerl-Installer vollstaendig: Beschaffung + Pruefung von TLPerl,
    Inno-Setup-Kompilierung, SHA-256-Pruefsumme.

.DESCRIPTION
    Schritte:
      1. scripts\fetch-tlperl.ps1  (Download, Integritaetspruefung, Extraktion,
         Versions- und Vollstaendigkeitspruefung, Lizenzdateien)
      2. README.txt und TLPerl-Installer.json fuer die Installation erzeugen
      3. Installer mit Inno Setup (ISCC.exe) kompilieren
      4. SHA-256-Pruefsumme des Installers schreiben

    Ergebnis in dist\:
      TLPerl-Setup-<Projektversion>-perl<Perlversion>-tl<TeXLive>-x64.exe
      TLPerl-Setup-<...>.exe.sha256

.PARAMETER SkipFetch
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

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\build.ps1
#>
[CmdletBinding()]
param(
    [switch]$SkipFetch,
    [string]$ArchivePath,
    [string]$UpstreamConfig,
    [string]$OutputDir,
    [string]$VersionOverride,
    [string]$IsccPath,
    [string]$SignToolCommand,
    [string]$StageDir
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
$project = Get-ProjectConfig
if (-not $OutputDir) { $OutputDir = Join-Path $root 'dist' }
if (-not $StageDir) { $StageDir = Join-Path $root 'work\stage' }

# ---------------------------------------------------------------------------
if ($SkipFetch -and (Test-Path -LiteralPath (Join-Path $StageDir 'upstream-info.json'))) {
    Write-Step 'TLPerl-Beschaffung uebersprungen (-SkipFetch), verwende vorhandenes Staging'
} else {
    $fetchArgs = @{ StageDir = $StageDir }
    if ($ArchivePath) { $fetchArgs.ArchivePath = $ArchivePath }
    if ($UpstreamConfig) { $fetchArgs.UpstreamConfig = $UpstreamConfig }
    & "$PSScriptRoot\fetch-tlperl.ps1" @fetchArgs | Out-Null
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
$baseName = "TLPerl-Setup-$version-perl$($info.perlVersion)-tl$($info.texliveRelease)-$($project.architecture)"
Write-Info "Installer-Version: $version"
Write-Info "Perl-Version:      $($info.perlVersion)"
Write-Info "TeX Live:          $($info.texliveRelease) (Schnappschuss $($info.texliveSnapshot))"
Write-Info "Dateiname:         $baseName.exe"

# ---------------------------------------------------------------------------
Write-Step 'Installationsbegleitdateien erzeugen'
$installInfo = [ordered]@{ installerVersion = $version }
foreach ($p in $info.PSObject.Properties) { $installInfo[$p.Name] = $p.Value }
[IO.File]::WriteAllText((Join-Path $StageDir 'TLPerl-Installer.json'), ($installInfo | ConvertTo-Json) + "`r`n", (New-Object Text.UTF8Encoding $false))

$readme = [IO.File]::ReadAllText((Join-Path $root 'installer\README-installed.txt'), [Text.Encoding]::UTF8)
$readme = $readme.Replace('@INSTALLER_VERSION@', $version).Replace('@PERL_VERSION@', $info.perlVersion).
    Replace('@TL_RELEASE@', "$($info.texliveRelease) ($($info.texliveSnapshot))").
    Replace('@UPSTREAM_URL@', $info.upstreamUrl).Replace('@UPSTREAM_SHA256@', $info.upstreamSha256)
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
$exe = Join-Path $OutputDir "$baseName.exe"
foreach ($old in @($exe, "$exe.sha256")) { if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force } }

$isccArgs = @(
    '/Q',
    "/DAppName=$($project.appName)",
    "/DAppGuid=$guid",
    "/DAppVersion=$version",
    "/DAppVersionNumeric=$versionNumeric",
    "/DAppPublisher=$($project.publisher)",
    "/DProjectUrl=$($project.projectUrl)",
    "/DPerlVersion=$($info.perlVersion)",
    "/DTLRelease=$($info.texliveRelease)",
    "/DStageDir=$stageFull",
    "/DOutputDir=$OutputDir",
    "/DOutputBaseFilename=$baseName",
    "/DMaxRelPathLen=$maxRel",
    "/DInnoVersionRequired=$innoVersion"
)
if ($SignToolCommand) {
    $isccArgs += "/Stlperlsign=$SignToolCommand"
    $isccArgs += '/DSignToolName=tlperlsign'
    Write-Info 'Signierung aktiviert (SignTool tlperlsign).'
} else {
    Write-Info 'Keine Signierung (unsignierter Build).'
}
$isccArgs += (Join-Path $root 'installer\tlperl.iss')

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
    Write-Info "Authenticode-Status: $($sig.Status)"
}

Write-Step 'Fertig'
Write-Ok "Installer: $exe"
Write-Ok "Groesse:   $([math]::Round((Get-Item -LiteralPath $exe).Length / 1MB, 1)) MB"
Write-Ok "SHA-256:   $hash"
Write-Output ([pscustomobject]@{ Installer = $exe; Sha256 = $hash; Version = $version; PerlVersion = $info.perlVersion })
