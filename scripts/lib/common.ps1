# Gemeinsame Hilfsfunktionen fuer die Build-, Test- und Wartungsskripte.
# Wird per Dot-Sourcing eingebunden:  . "$PSScriptRoot\lib\common.ps1"
#
# Kompatibel mit Windows PowerShell 5.1 und PowerShell 7.
# Diese Datei muss als UTF-8 MIT BOM gespeichert sein (siehe .editorconfig),
# sonst liest Windows PowerShell 5.1 Umlaute falsch.

Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Fortschrittsbalken bremsen Invoke-WebRequest massiv
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Get-RepoRoot { return $script:RepoRoot }

function Write-Step([string]$Message) {
    Write-Host ''
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Info([string]$Message) { Write-Host "    $Message" }

function Write-Ok([string]$Message) { Write-Host "    OK: $Message" -ForegroundColor Green }

function Read-JsonFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { throw "Konfigurationsdatei nicht gefunden: $Path" }
    $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
    return $text | ConvertFrom-Json
}

function Get-ProjectConfig { return Read-JsonFile (Join-Path $script:RepoRoot 'config\project.json') }

function Get-UpstreamConfig([string]$Path) {
    if (-not $Path) { $Path = Join-Path $script:RepoRoot 'config\upstream.json' }
    return Read-JsonFile $Path
}

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-Sha512([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA512).Hash.ToLowerInvariant()
}

function New-CleanDirectory([string]$Path) {
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
    New-Item -ItemType Directory -Path $Path -Force | Out-Null
    return (Resolve-Path -LiteralPath $Path).Path
}

# Laedt eine Datei herunter. Verwendet curl.exe (seit Windows 10 1803 Teil von
# Windows, deutlich schneller als Invoke-WebRequest unter PowerShell 5.1),
# sonst Invoke-WebRequest. Laedt zuerst in eine .part-Datei, damit ein
# abgebrochener Download nie als fertige Datei liegen bleibt.
# -Quiet unterdrueckt die Fehlermeldung von curl (fuer optionale Dateien, deren
# Fehlen erwartet sein kann); eine Ausnahme wird trotzdem ausgeloest.
function Invoke-Download([string]$Url, [string]$OutFile, [int]$TimeoutSec = 900, [switch]$Quiet) {
    $part = "$OutFile.part"
    if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force }
    $dir = Split-Path -Parent $OutFile
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if ($Url -match '^file:') {
        Copy-Item -LiteralPath ([Uri]$Url).LocalPath -Destination $part
    } else {
        # Select-Object -First 1: Es kann mehrere curl.exe im PATH geben (z. B.
        # Windows und Git for Windows auf GitHub-Runnern); dann liefert
        # Get-Command ein Array und .Source waere kein gueltiger Pfad.
        $curl = Get-Command curl.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($curl) {
            $curlArgs = @('--silent', '--fail', '--location', '--proto', '=https', '--tlsv1.2',
                          '--retry', '3', '--retry-delay', '5', '--max-time', "$TimeoutSec", '--output', $part, $Url)
            if (-not $Quiet) { $curlArgs = @('--show-error') + $curlArgs }
            & $curl.Source @curlArgs
            if ($LASTEXITCODE -ne 0) {
                if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force }
                throw "Download fehlgeschlagen (curl Exit-Code $LASTEXITCODE): $Url"
            }
        } else {
            if ($Url -notmatch '^https://') { throw "Nur HTTPS-Downloads sind erlaubt: $Url" }
            Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $part -TimeoutSec $TimeoutSec
        }
    }
    Move-Item -LiteralPath $part -Destination $OutFile -Force
}

# Laedt eine Datei mit festgelegter SHA-256 (und optional Groesse) herunter.
# Probiert alle URLs der Reihe nach. Eine bereits vorhandene Datei mit
# korrekter Pruefsumme wird wiederverwendet (Download-Cache).
# Eine Datei mit falscher Pruefsumme wird NIE verwendet.
function Get-VerifiedDownload {
    param(
        [Parameter(Mandatory)] [string[]]$Urls,
        [Parameter(Mandatory)] [string]$OutFile,
        [Parameter(Mandatory)] [string]$Sha256,
        [long]$Size = 0
    )
    $expected = $Sha256.ToLowerInvariant()
    if ($expected -notmatch '^[0-9a-f]{64}$') { throw "Ungueltige SHA-256 in der Konfiguration: '$Sha256'" }

    if (Test-Path -LiteralPath $OutFile) {
        if ((Get-Sha256 $OutFile) -eq $expected) {
            Write-Ok "Zwischengespeicherte Datei hat die erwartete SHA-256: $OutFile"
            return
        }
        Write-Warning "Zwischengespeicherte Datei hat eine falsche Pruefsumme und wird verworfen: $OutFile"
        Remove-Item -LiteralPath $OutFile -Force
    }

    $errors = @()
    foreach ($url in $Urls) {
        Write-Info "Lade herunter: $url"
        $problem = $null
        try {
            Invoke-Download -Url $url -OutFile $OutFile
            $actualSize = (Get-Item -LiteralPath $OutFile).Length
            $actual = Get-Sha256 $OutFile
            if ($Size -gt 0 -and $actualSize -ne $Size) { $problem = "falsche Groesse $actualSize (erwartet $Size)" }
            elseif ($actual -ne $expected) { $problem = "falsche SHA-256 $actual (erwartet $expected)" }
        } catch {
            $problem = $_.Exception.Message
        }
        if ($problem) {
            Write-Warning "Quelle verworfen: $url -> $problem"
            $errors += "$url -> $problem"
            if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
            continue
        }
        Write-Ok "SHA-256 stimmt: $actual"
        return
    }
    throw ("Keine Quelle lieferte eine Datei mit der erwarteten Pruefsumme:`n  " + ($errors -join "`n  "))
}

# Liefert den einzigen Wurzelordner eines ZIP-Archivs (z. B. install-tl-20260301)
# und prueft dabei alle Eintragsnamen auf unsichere Pfade (Zip-Slip).
function Get-ZipRootFolder([System.IO.Compression.ZipArchive]$Zip) {
    $roots = @{}
    foreach ($e in $Zip.Entries) {
        $name = $e.FullName
        if ($name -match '(^|[\\/])\.\.([\\/]|$)' -or $name -match '^[\\/]' -or $name -match '^[A-Za-z]:' -or $name.Contains('\')) {
            throw "Unsicherer Pfad im Archiv: '$name'"
        }
        $roots[($name -split '/')[0]] = $true
    }
    if ($roots.Count -ne 1) {
        throw "Unerwartete Archivstruktur: erwartet genau einen Wurzelordner, gefunden: $(@($roots.Keys) -join ', ')"
    }
    return @($roots.Keys)[0]
}

# Extrahiert alle Dateien unterhalb von <Wurzel>/<SubPath>/ nach $Destination.
# Gibt die Anzahl der extrahierten Dateien zurueck.
function Expand-ZipSubtree {
    param(
        [Parameter(Mandatory)] [string]$ZipPath,
        [Parameter(Mandatory)] [string]$SubPath,
        [Parameter(Mandatory)] [string]$Destination
    )
    $destFull = [IO.Path]::GetFullPath($Destination).TrimEnd('\') + '\'
    $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $root = Get-ZipRootFolder $zip
        $prefix = "$root/$($SubPath.Trim('/'))/"
        $count = 0
        foreach ($e in $zip.Entries) {
            if (-not $e.FullName.StartsWith($prefix, [StringComparison]::Ordinal)) { continue }
            $rel = $e.FullName.Substring($prefix.Length)
            if ($rel -eq '' -or $rel.EndsWith('/')) { continue }   # Verzeichniseintrag
            $target = [IO.Path]::GetFullPath((Join-Path $destFull ($rel -replace '/', '\')))
            if (-not $target.StartsWith($destFull, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Unsicherer Pfad im Archiv: '$($e.FullName)'"
            }
            $parent = Split-Path -Parent $target
            if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $target, $false)
            $count++
        }
        if ($count -eq 0) { throw "Das Archiv enthaelt keinen Ordner '$SubPath' unterhalb von '$root'." }
        return $count
    } finally {
        $zip.Dispose()
    }
}

# Extrahiert eine einzelne Datei <Wurzel>/<RelPath> aus dem Archiv.
function Expand-ZipFile([string]$ZipPath, [string]$RelPath, [string]$Destination) {
    $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $root = Get-ZipRootFolder $zip
        $entry = $zip.GetEntry("$root/$RelPath")
        if (-not $entry) { throw "Datei '$RelPath' fehlt im Archiv." }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $Destination, $true)
    } finally {
        $zip.Dispose()
    }
}

# SHA-256 aller Dateien unterhalb von <Wurzel>/<SubPath>/ direkt aus dem ZIP
# (ohne Entpacken). Ergebnis: Hashtable relativer Pfad -> Hash.
function Get-ZipSubtreeHashes([string]$ZipPath, [string]$SubPath) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $zip = [IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        $root = Get-ZipRootFolder $zip
        $prefix = "$root/$($SubPath.Trim('/'))/"
        $result = @{}
        foreach ($e in $zip.Entries) {
            if (-not $e.FullName.StartsWith($prefix, [StringComparison]::Ordinal) -or $e.FullName.EndsWith('/')) { continue }
            $s = $e.Open()
            try { $result[$e.FullName.Substring($prefix.Length)] = [BitConverter]::ToString($sha.ComputeHash($s)).Replace('-', '').ToLowerInvariant() }
            finally { $s.Dispose() }
        }
        return $result
    } finally {
        $zip.Dispose()
        $sha.Dispose()
    }
}

# Fuehrt ein Programm aus und liefert Exit-Code und gesamte Ausgabe (stdout+stderr).
# Argumente werden einzeln uebergeben; Pfade mit Leerzeichen sind sicher.
function Invoke-Native {
    param(
        [Parameter(Mandatory)] [string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$WorkingDirectory,
        [hashtable]$Environment,
        [int]$TimeoutSec = 0
    )
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $FilePath
    $psi.Arguments = (($Arguments | ForEach-Object { ConvertTo-CommandLineArgument $_ }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    if ($WorkingDirectory) { $psi.WorkingDirectory = $WorkingDirectory }
    if ($Environment) {
        foreach ($k in $Environment.Keys) { $psi.EnvironmentVariables[$k] = [string]$Environment[$k] }
    }
    $p = [Diagnostics.Process]::Start($psi)
    $stdoutTask = $p.StandardOutput.ReadToEndAsync()
    $stderrTask = $p.StandardError.ReadToEndAsync()
    if ($TimeoutSec -gt 0) {
        if (-not $p.WaitForExit($TimeoutSec * 1000)) {
            try { $p.Kill() } catch { }
            throw "Zeitlimit ($TimeoutSec s) ueberschritten: $FilePath $($psi.Arguments)"
        }
    }
    $p.WaitForExit()
    return [pscustomobject]@{
        ExitCode = $p.ExitCode
        StdOut   = $stdoutTask.Result
        StdErr   = $stderrTask.Result
        Output   = $stdoutTask.Result + $stderrTask.Result
    }
}

# Quoting nach den Regeln von CommandLineToArgvW / MSVC-Laufzeit.
function ConvertTo-CommandLineArgument([string]$Arg) {
    if ($Arg -ne '' -and $Arg -notmatch '[\s"]') { return $Arg }
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('"')
    $backslashes = 0
    foreach ($ch in $Arg.ToCharArray()) {
        if ($ch -eq '\') { $backslashes++; continue }
        if ($ch -eq '"') { [void]$sb.Append('\' * (2 * $backslashes + 1)); [void]$sb.Append('"') }
        else { [void]$sb.Append('\' * $backslashes); [void]$sb.Append($ch) }
        $backslashes = 0
    }
    [void]$sb.Append('\' * (2 * $backslashes))
    [void]$sb.Append('"')
    return $sb.ToString()
}

# Sucht den Inno-Setup-Kommandozeilencompiler ISCC.exe.
# Reihenfolge: ausdruecklich angegeben, $env:ISCC, Installationsort von
# install-build-tools.ps1 ($Preferred), PATH, uebliche Ordner. Die Version
# prueft das .iss-Skript beim Kompilieren (InnoVersionRequired).
function Find-Iscc([string]$Hint, [string]$Preferred) {
    $candidates = @()
    if ($Hint) { $candidates += $Hint }
    if ($env:ISCC) { $candidates += $env:ISCC }
    if ($Preferred) { $candidates += $Preferred }
    $cmd = Get-Command ISCC.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $candidates += $cmd.Source }
    foreach ($base in @("$env:LOCALAPPDATA\Programs", $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $base) { continue }
        foreach ($v in @('Inno Setup 7', 'Inno Setup 6')) { $candidates += (Join-Path $base "$v\ISCC.exe") }
    }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { return (Resolve-Path -LiteralPath $c).Path }
    }
    throw "ISCC.exe (Inno Setup) nicht gefunden. Bitte zuerst scripts\install-build-tools.ps1 ausfuehren oder -IsccPath angeben."
}

# Liest Wert und Typ von HKCU\Environment\Path OHNE Variablen zu expandieren.
function Get-UserPathRaw {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
    try {
        if (-not $key -or ($key.GetValueNames() -notcontains 'Path')) { return $null }
        return [pscustomobject]@{
            Value = [string]$key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            Kind  = [string]$key.GetValueKind('Path')
        }
    } finally { if ($key) { $key.Close() } }
}

# PATH, wie ihn ein NEU gestarteter Prozess sehen wuerde (Maschine + Benutzer).
function Get-FreshPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    return (@($machine, $user) | Where-Object { $_ }) -join ';'
}
