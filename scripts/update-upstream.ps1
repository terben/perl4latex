<#
.SYNOPSIS
    Wartungswerkzeug: prueft, ob es eine neue stabile Perl-Version oder ein neues
    Compiler-Paket gibt, und traegt sie auf Wunsch in config\upstream.json ein.

.DESCRIPTION
    Dieses Skript ist bewusst vom Release-Build (build.ps1) getrennt. Der Build
    verwendet ausschliesslich die in config\upstream.json festgelegten Werte.

    Perl: Die SHA-256 wird aus zwei Quellen bezogen (www.cpan.org und metaCPAN)
    und mit der selbst heruntergeladenen Datei verglichen. Nur wenn alle drei
    uebereinstimmen, wird die Version uebernommen. Das ist KEINE Signaturpruefung.

    Compiler: Pakete von WinLibs auf GitHub. Verglichen werden die von GitHub
    berechnete Pruefsumme, die .sha256-Datei des Anbieters und der eigene Download.

    Es wird nichts kompiliert oder aus den Downloads gestartet.

.PARAMETER CheckOnly
    Nur anzeigen, ob es neuere Versionen gibt. Die Konfiguration bleibt unveraendert.

.PARAMETER PerlVersion
    Bestimmte Perl-Version statt der neuesten stabilen, z. B. 5.44.1.

.PARAMETER Compiler
    Auch den Compiler auf das neueste WinLibs-Paket (GCC, UCRT, POSIX-Threads,
    ohne LLVM) umstellen. Nur sinnvoll, wenn es einen Grund dafuer gibt.

.PARAMETER Write
    config\upstream.json aktualisieren.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -Write
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [string]$PerlVersion,
    [switch]$Compiler,
    [switch]$Write
)

. "$PSScriptRoot\lib\common.ps1"

$root = Get-RepoRoot
$configPath = Join-Path $root 'config\upstream.json'
$cfg = Get-UpstreamConfig
$downloads = Join-Path $root 'work\downloads'

function Get-WebText([string]$Url) {
    # Eigene Datei je Abruf, damit sich gleichzeitige Laeufe nicht stoeren.
    $file = Join-Path $root "work\web-$([guid]::NewGuid().ToString('N')).tmp"
    try {
        Invoke-Download -Url $Url -OutFile $file -TimeoutSec 120
        return [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
    } finally { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
}

# Laedt nach work\downloads (dort findet build.ps1 die Datei wieder) und
# bricht ab, wenn die Pruefsumme nicht stimmt.
function Get-Checked([string]$Url, [string]$Name, [string]$Sha256) {
    $file = Join-Path $downloads $Name
    Get-VerifiedDownload -Urls @($Url) -OutFile $file -Sha256 $Sha256 | Out-Null
    return (Get-Item -LiteralPath $file).Length
}

# ---------------------------------------------------------------------------
Write-Step 'Neueste stabile Perl-Version ermitteln (www.cpan.org)'
# Stabile Versionen haben eine gerade zweite Zahl (5.42, 5.44); ungerade sind Entwicklerversionen.
$versions = @([regex]::Matches((Get-WebText 'https://www.cpan.org/src/5.0/'), 'perl-(5\.\d*[02468]\.\d+)\.tar\.gz') |
    ForEach-Object { [version]$_.Groups[1].Value } | Sort-Object -Unique)
if (-not $versions.Count) { throw 'Keine Perl-Versionen gefunden. Hat sich der Aufbau von www.cpan.org geaendert?' }
$latest = [string]$versions[-1]
$pinned = [version]$cfg.perl.version
$sameSeries = [string]@($versions | Where-Object { $_.Minor -eq $pinned.Minor } | Select-Object -Last 1)[0]
Write-Info "Festgelegt:               $pinned"
Write-Info "Neueste derselben Reihe:  $sameSeries"
Write-Info "Neueste stabile Version:  $latest"

Write-Step 'Neuestes Compiler-Paket ermitteln (WinLibs, GitHub)'
$pattern = '^winlibs-x86_64-posix-seh-gcc-(\d+\.\d+\.\d+)-mingw-w64ucrt-([0-9.]+)-(r\d+)\.zip$'
$releases = Get-WebText 'https://api.github.com/repos/brechtsanders/winlibs_mingw/releases?per_page=30' | ConvertFrom-Json
$found = $null
foreach ($rel in ($releases | Where-Object { -not $_.prerelease -and -not $_.draft } | Sort-Object published_at -Descending)) {
    $asset = @($rel.assets | Where-Object { $_.name -match $pattern }) | Select-Object -First 1
    if ($asset) { $found = [pscustomobject]@{ Tag = $rel.tag_name; Asset = $asset }; break }
}
if (-not $found) { throw 'Kein passendes WinLibs-Paket gefunden. Hat sich das Namensschema geaendert?' }
Write-Info "Festgelegt: $($cfg.compiler.archiveFileName)"
Write-Info "Neuestes:   $($found.Asset.name)"

Write-Step 'Zusatzmodule pruefen (metaCPAN)'
foreach ($m in @($cfg.modules)) {
    $new = [string](Get-WebText "https://fastapi.metacpan.org/v1/download_url/$($m.name)" | ConvertFrom-Json).version
    $note = if ($new -eq $m.version) { 'aktuell' } else { "neu: $new (von Hand eintragen, docs/MAINTENANCE.md, 6.3)" }
    Write-Info "$($m.name) $($m.version): $note"
}

if ($CheckOnly) {
    Write-Host ''
    if ([version]$latest -gt $pinned) {
        Write-Host '    NEUE PERL-VERSION VERFUEGBAR. Vorgehen: docs/MAINTENANCE.md, Abschnitt "Update".' -ForegroundColor Yellow
    } else { Write-Ok 'Perl ist aktuell.' }
    if ($found.Asset.name -ne $cfg.compiler.archiveFileName) {
        Write-Info 'Es gibt ein anderes Compiler-Paket. Ein Wechsel ist nur bei Bedarf noetig (docs/MAINTENANCE.md).'
    }
    return
}

# ---------------------------------------------------------------------------
if (-not $PerlVersion) { $PerlVersion = $latest }
if ($PerlVersion -notmatch '^5\.\d*[02468]\.\d+$') { throw "Keine stabile Perl-Version: $PerlVersion" }
Write-Step "Perl $PerlVersion pruefen"
$name = "perl-$PerlVersion.tar.gz"
$url = "https://www.cpan.org/src/5.0/$name"
$shaCpan = ((Get-WebText "$url.sha256.txt").Trim() -split '\s+')[0].ToLowerInvariant()
$query = [Uri]::EscapeDataString("name:`"perl-$PerlVersion`"")
$hits = (Get-WebText "https://fastapi.metacpan.org/v1/release/_search?q=$query&_source=name,checksum_sha256&size=5" | ConvertFrom-Json).hits.hits
$shaMeta = @($hits | ForEach-Object { $_._source } | Where-Object { $_.name -eq "perl-$PerlVersion" } | ForEach-Object { $_.checksum_sha256 } | Sort-Object -Unique)
if ($shaMeta.Count -ne 1) { throw "metaCPAN liefert keine eindeutige Pruefsumme fuer perl-$PerlVersion." }
if ($shaCpan -ne $shaMeta[0]) { throw "CPAN und metaCPAN nennen UNTERSCHIEDLICHE Pruefsummen: $shaCpan / $($shaMeta[0]). Abbruch." }
Write-Ok "CPAN und metaCPAN nennen dieselbe SHA-256: $shaCpan"
$size = Get-Checked $url $name $shaCpan
$newPerl = [ordered]@{
    version          = $PerlVersion
    archiveFileName  = $name
    urls             = @($url, "https://cpan.metacpan.org/src/5.0/$name")
    size             = $size
    sha256           = $shaCpan
    expectedArchname = $cfg.perl.expectedArchname
    verification     = [ordered]@{
        method     = "SHA-256 stimmt mit www.cpan.org ($name.sha256.txt) und mit der metaCPAN-API (checksum_sha256) ueberein. Keine Signaturpruefung."
        verifiedOn = (Get-Date -Format 'yyyy-MM-dd')
    }
}

$newCompiler = $null
if ($Compiler) {
    Write-Step "Compiler $($found.Asset.name) pruefen"
    $null = $found.Asset.name -match $pattern
    $gccVersion = $Matches[1]; $mingwVersion = $Matches[2]; $revision = $Matches[3]
    if ([string]$found.Asset.digest -notmatch '^sha256:([0-9a-f]{64})$') { throw 'GitHub nennt keine SHA-256 fuer das Paket.' }
    $shaGitHub = $Matches[1]
    $shaVendor = ((Get-WebText "$($found.Asset.browser_download_url).sha256").Trim() -split '\s+')[0].ToLowerInvariant()
    if ($shaGitHub -ne $shaVendor) { throw "GitHub und WinLibs nennen UNTERSCHIEDLICHE Pruefsummen: $shaGitHub / $shaVendor. Abbruch." }
    Write-Ok "GitHub und WinLibs nennen dieselbe SHA-256: $shaGitHub"
    $size = Get-Checked $found.Asset.browser_download_url $found.Asset.name $shaGitHub
    $newCompiler = [ordered]@{
        name            = "WinLibs GCC $gccVersion (MinGW-w64 $mingwVersion, UCRT, POSIX-Threads), Release $revision"
        version         = $gccVersion
        releaseTag      = $found.Tag
        archiveFileName = $found.Asset.name
        urls            = @($found.Asset.browser_download_url)
        size            = $size
        sha256          = $shaGitHub
    }
}

# ---------------------------------------------------------------------------
Write-Step 'Ergebnis'
$json = Read-JsonFile $configPath
$json.perl = [pscustomobject]$newPerl
if ($newCompiler) { $json.compiler = [pscustomobject]$newCompiler }
Write-Host ([pscustomobject]@{ perl = $json.perl; compiler = $json.compiler } | ConvertTo-Json -Depth 5)
if (-not $Write) {
    Write-Info 'Nichts geschrieben. Mit -Write wird config\upstream.json aktualisiert.'
    return
}
[IO.File]::WriteAllText($configPath, ($json | ConvertTo-Json -Depth 10) + "`n", (New-Object Text.UTF8Encoding $false))
Write-Ok "config\upstream.json aktualisiert. Naechste Schritte: docs/MAINTENANCE.md, Abschnitt 'Update'."
