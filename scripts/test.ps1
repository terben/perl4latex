<#
.SYNOPSIS
    Automatisierte Tests fuer Build-Skripte und Installer (Installation, Latexmk/
    MiKTeX, Wiederholung, Upgrade, fremdes Perl, Deinstallation, PATH).

.DESCRIPTION
    ACHTUNG: Die Installationstests installieren und deinstallieren Perl4LaTeX
    WIRKLICH fuer den aktuellen Benutzer und veraendern dabei voruebergehend den
    Benutzer-PATH (HKCU\Environment\Path). Der urspruengliche Wert wird vorher in
    work\tests\path-backup.txt gesichert und am Ende exakt (inkl. Registry-Typ)
    wiederhergestellt - auch wenn Tests fehlschlagen.
    Am besten in einer Test-VM, Windows-Sandbox oder auf einem CI-Runner ausfuehren.

    Ist Perl4LaTeX fuer den Benutzer bereits installiert, bricht der Test ab, statt
    die vorhandene Installation anzutasten.

    Ergebnis: Konsolenausgabe und Markdown-Bericht in work\test-results\.
    Exit-Code 0 = alle ausgefuehrten Tests bestanden.

.PARAMETER Installer
    Zu testender Installer. Standard: neuester dist\Perl4LaTeX-Setup-*.exe.

.PARAMETER PreviousInstaller
    Optional: aelterer Installer fuer einen echten Versions-Upgrade-Test
    (z. B. mit aelterer Perl-Version gebaut, siehe docs/MAINTENANCE.md).

.PARAMETER OtherPerlDir
    Optional: bin-Ordner einer echten anderen Perl-Installation (z. B.
    C:\Strawberry\perl\bin). Ohne Angabe wird eine andere Perl-Installation
    simuliert (Kopie von Perl4LaTeX in einem fremden Ordner).

.PARAMETER DefaultInstallDir
    Ohne /DIR installieren, also in den Standardordner %LOCALAPPDATA%\Perl4LaTeX.
    Ohne diesen Schalter wird in einen Testordner mit Leerzeichen und Umlauten
    installiert.

.PARAMETER RequireLatex
    Fehlt MiKTeX/Latexmk, gelten die LaTeX-Tests als FEHLGESCHLAGEN statt
    uebersprungen (fuer CI).

.PARAMETER Release
    Freigabelauf (CI und vor jedem Release). Verlangt -PreviousInstaller und
    -OtherPerlDir, schliesst -RequireLatex ein und besteht nur, wenn vor der
    Installation kein Perl im PATH steht und JEDER Pflichttest gelaufen und bestanden
    ist. Uebersprungene oder fehlende Tests gelten als Fehler.

.PARAMETER Suite
    Teilmenge: Static, Stage, Install (Installations-, LaTeX-, Upgrade-,
    Deinstallationstests). Standard: alle.

.PARAMETER LatexTimeoutSec
    Zeitlimit je Latexmk-Aufruf (Standard 1200 s; MiKTeX laedt beim ersten
    Lauf Pakete nach).

.PARAMETER SetupTimeoutSec
    Zeitlimit je Installer-/Deinstallationsaufruf (Standard 600 s). Eine
    stille Installation, die z. B. auf ein Meldungsfenster wartet, wird danach
    beendet und als Fehler gewertet.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\test.ps1
#>
[CmdletBinding()]
param(
    [string]$Installer,
    [string]$PreviousInstaller,
    [string]$StageDir,
    [string]$OtherPerlDir,
    [switch]$DefaultInstallDir,
    [switch]$SkipLatex,
    [switch]$RequireLatex,
    [switch]$Release,
    [string[]]$Suite = @('Static', 'Stage', 'Install'),
    [int]$LatexTimeoutSec = 1200,
    [int]$SetupTimeoutSec = 600
)

. "$PSScriptRoot\lib\common.ps1"

# "-Suite Static,Stage" kommt bei "powershell -File" als EIN String an.
$Suite = @($Suite | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($s in $Suite) { if ($s -notin @('Static', 'Stage', 'Install')) { throw "Unbekannte Suite '$s' (erlaubt: Static, Stage, Install)" } }

# Pflichttests eines Freigabelaufs (-Release). Neue Tests hier ergaenzen.
$requiredIds = @(
    1..5 | ForEach-Object { "S$_" }
    0..12 | ForEach-Object { "F$_" }
    'R1'
    1..10 | ForEach-Object { "I$_" }
    1..8 | ForEach-Object { "L$_" }
    1..4 | ForEach-Object { "U$_" }
    'P1', 'P2'
    1..10 | ForEach-Object { "D$_" }
    'Z1'
)
if ($Release) {
    if (-not $PreviousInstaller -or -not $OtherPerlDir) { throw '-Release braucht -PreviousInstaller und -OtherPerlDir.' }
    if ($SkipLatex -or $DefaultInstallDir -or $Suite.Count -ne 3) { throw '-Release laesst sich nicht mit -SkipLatex, -DefaultInstallDir oder -Suite kombinieren.' }
    if (-not (Test-Path -LiteralPath (Join-Path $OtherPerlDir 'perl.exe'))) { throw "Kein perl.exe in -OtherPerlDir: $OtherPerlDir" }
    $RequireLatex = $true
}

$root = Get-RepoRoot
$project = Get-ProjectConfig
$upstream = Get-UpstreamConfig
$guid = ([string]$project.appId).Trim('{', '}')
$uninstallKeyPath = "Software\Microsoft\Windows\CurrentVersion\Uninstall\{$guid}_is1"
$stateKeyPath = 'Software\Perl4LaTeX\Installer'
$testsDir = Join-Path $root 'work\tests'
$resultsDir = Join-Path $root 'work\test-results'
if (-not $StageDir) { $StageDir = Join-Path $root 'work\stage' }
$StageDir = [IO.Path]::GetFullPath($StageDir)
New-Item -ItemType Directory -Force -Path $testsDir, $resultsDir | Out-Null

# ===========================================================================
#  Testrahmen
# ===========================================================================
$script:Results = New-Object System.Collections.ArrayList

function Add-Result([string]$Id, [string]$Name, [string]$Status, [string]$Expected, [string]$Actual) {
    [void]$script:Results.Add([pscustomobject]@{ Id = $Id; Name = $Name; Status = $Status; Expected = $Expected; Actual = $Actual })
    $color = @{ PASS = 'Green'; FAIL = 'Red'; SKIP = 'Yellow' }[$Status]
    Write-Host ("[{0}] {1} {2}" -f $Status, $Id, $Name) -ForegroundColor $color
    if ($Status -ne 'PASS' -and $Actual) { Write-Host "       $Actual" -ForegroundColor $color }
}

# Fuehrt einen Testfall aus. Der Skriptblock liefert eine kurze Beschreibung des
# tatsaechlichen Ergebnisses oder wirft eine Ausnahme (= Test fehlgeschlagen).
function Test-Case([string]$Id, [string]$Name, [string]$Expected, [scriptblock]$Body) {
    try {
        $actual = & $Body
        Add-Result $Id $Name 'PASS' $Expected ([string]($actual -join ' '))
        return $true
    } catch {
        Add-Result $Id $Name 'FAIL' $Expected $_.Exception.Message
        return $false
    }
}

function Skip-Case([string]$Id, [string]$Name, [string]$Reason) { Add-Result $Id $Name 'SKIP' '' $Reason }

function Assert-True([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }

# ===========================================================================
#  Hilfsfunktionen: Registry, PATH, Installer
# ===========================================================================
if (-not ('P4LTestNative' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class P4LTestNative {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam,
        uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
'@
}

function Send-EnvironmentChange {
    $r = [UIntPtr]::Zero
    [void][P4LTestNative]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$r)
}

# Schreibt HKCU\Environment\Path exakt (Wert + Typ). $Raw = $null loescht den Wert.
function Set-UserPathRaw($Raw) {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    try {
        if ($null -eq $Raw) {
            if ($key.GetValueNames() -contains 'Path') { $key.DeleteValue('Path') }
        } else {
            $kind = [Microsoft.Win32.RegistryValueKind]$Raw.Kind
            $key.SetValue('Path', [string]$Raw.Value, $kind)
        }
    } finally { $key.Close() }
    Send-EnvironmentChange
}

function Format-PathRaw($Raw) { if ($null -eq $Raw) { return '<nicht vorhanden>' } return "[$($Raw.Kind)] $($Raw.Value)" }

function Test-PathRawEqual($A, $B) {
    if ($null -eq $A -or $null -eq $B) { return ($null -eq $A -and $null -eq $B) }
    return ($A.Value -ceq $B.Value -and $A.Kind -eq $B.Kind)
}

function Get-PathEntryCount([string]$PathValue, [string]$Dir) {
    $want = $Dir.TrimEnd('\').ToLowerInvariant()
    return @($PathValue -split ';' | Where-Object { $_.Trim() -and ([Environment]::ExpandEnvironmentVariables($_.Trim().Trim('"')).TrimEnd('\').ToLowerInvariant() -eq $want) }).Count
}

function Resolve-InPath([string]$Name, [string]$PathValue) {
    foreach ($d in ($PathValue -split ';')) {
        $d = $d.Trim().Trim('"')
        if (-not $d) { continue }
        $d = [Environment]::ExpandEnvironmentVariables($d)
        $c = Join-Path $d $Name
        if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
    return $null
}

# Fuehrt ein Programm so aus, wie es ein NEU gestartetes Programm (z. B. VS Code
# nach Neustart) tun wuerde: mit dem aktuellen PATH aus der Registry.
function Invoke-WithFreshPath([string]$Name, [string[]]$Arguments, [string]$WorkingDirectory, [int]$TimeoutSec = 300, [hashtable]$ExtraEnv = @{}) {
    $fresh = Get-FreshPath
    $exe = Resolve-InPath $Name $fresh
    if (-not $exe) { throw "$Name wurde im aktuellen PATH nicht gefunden." }
    if (-not $WorkingDirectory) { $WorkingDirectory = $testsDir }
    $envVars = @{ Path = $fresh }
    foreach ($k in $ExtraEnv.Keys) { $envVars[$k] = $ExtraEnv[$k] }
    $r = Invoke-Native -FilePath $exe -Arguments $Arguments -WorkingDirectory $WorkingDirectory -Environment $envVars -TimeoutSec $TimeoutSec
    $r | Add-Member -NotePropertyName Exe -NotePropertyValue $exe
    return $r
}

function Get-UninstallEntry {
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($uninstallKeyPath)
    if (-not $k) { return $null }
    try {
        return [pscustomobject]@{
            DisplayName     = $k.GetValue('DisplayName')
            DisplayVersion  = $k.GetValue('DisplayVersion')
            InstallLocation = $k.GetValue('InstallLocation')
            UninstallString = $k.GetValue('UninstallString')
        }
    } finally { $k.Close() }
}

function Test-MachineUninstallEntry {
    foreach ($view in @('Registry64', 'Registry32')) {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $view)
        $k = $base.OpenSubKey($uninstallKeyPath)
        if ($k) { $k.Close(); return $true }
    }
    return $false
}

function Get-StateValue([string]$Name) {
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($stateKeyPath)
    if (-not $k) { return $null }
    try { return $k.GetValue($Name) } finally { $k.Close() }
}

$script:LogCounter = 0
function Invoke-Installer([string]$Path, [string]$Dir, [string]$Tag) {
    $script:LogCounter++
    $log = Join-Path $testsDir ("setup-{0:00}-{1}.log" -f $script:LogCounter, $Tag)
    $setupArgs = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$log`"")
    if ($Dir) { $setupArgs += "/DIR=`"$Dir`"" }
    $p = Start-Process -FilePath $Path -ArgumentList $setupArgs -PassThru
    $exitCode = Wait-SetupProcess $p $log
    $text = if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Raw -Encoding UTF8 } else { '' }
    return [pscustomobject]@{ ExitCode = $exitCode; Log = $log; LogText = $text }
}

# Wartet auf Setup/Uninstall. Eine stille Installation darf nie auf eine Eingabe
# warten (z. B. ein nicht unterdrueckbares Meldungsfenster). Haengt sie, wird
# sie nach $SetupTimeoutSec beendet und der Test schlaegt mit Hinweis fehl.
function Wait-SetupProcess([System.Diagnostics.Process]$Process, [string]$Log) {
    $null = $Process.Handle   # sonst liefert Windows PowerShell evtl. keinen ExitCode
    if (-not $Process.WaitForExit($SetupTimeoutSec * 1000)) {
        & taskkill.exe /PID $Process.Id /T /F 2>&1 | Out-Null
        throw "Setup reagiert nach $SetupTimeoutSec s nicht mehr (wartet es auf eine Eingabe?) und wurde beendet. Log: $Log"
    }
    return $Process.ExitCode
}

function Invoke-Uninstaller([string]$Tag) {
    $entry = Get-UninstallEntry
    if (-not $entry) { throw 'Kein Deinstallationseintrag vorhanden.' }
    $exe = ([string]$entry.UninstallString).Trim('"')
    $script:LogCounter++
    $log = Join-Path $testsDir ("uninstall-{0:00}-{1}.log" -f $script:LogCounter, $Tag)
    $p = Start-Process -FilePath $exe -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$log`"") -PassThru
    $null = Wait-SetupProcess $p $log
    # Der Inno-Uninstaller startet eine Kopie von sich selbst und kehrt sofort
    # zurueck. Daher warten, bis der Deinstallationseintrag verschwunden ist.
    $deadline = (Get-Date).AddSeconds(180)
    while ((Get-UninstallEntry) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    Start-Sleep -Seconds 2
    $text = if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Raw -Encoding UTF8 } else { '' }
    return [pscustomobject]@{ ExitCode = $p.ExitCode; Log = $log; LogText = $text; Finished = -not (Get-UninstallEntry) }
}

# Vergleicht den installierten Ordner mit dem Staging-Verzeichnis (Dateiliste + SHA-256).
function Compare-InstalledTree([string]$AppDir) {
    if (-not (Test-Path -LiteralPath (Join-Path $stageDir 'Perl4LaTeX-Installer.json'))) { throw 'Staging fehlt - Vergleich nicht moeglich' }
    $diffs = @()
    foreach ($sub in @('perl', 'licenses')) {
        $a = Join-Path $stageDir $sub
        $b = Join-Path $AppDir $sub
        $listA = @{}; $listB = @{}
        Get-ChildItem -LiteralPath $a -Recurse -File | ForEach-Object { $listA[$_.FullName.Substring($a.Length)] = $_ }
        if (Test-Path -LiteralPath $b) { Get-ChildItem -LiteralPath $b -Recurse -File | ForEach-Object { $listB[$_.FullName.Substring($b.Length)] = $_ } }
        foreach ($k in $listA.Keys) {
            if (-not $listB.ContainsKey($k)) { $diffs += "fehlt: $sub$k"; continue }
            if ($listA[$k].Length -ne $listB[$k].Length -or (Get-Sha256 $listA[$k].FullName) -ne (Get-Sha256 $listB[$k].FullName)) { $diffs += "abweichend: $sub$k" }
        }
        foreach ($k in $listB.Keys) { if (-not $listA.ContainsKey($k)) { $diffs += "ueberzaehlig: $sub$k" } }
    }
    foreach ($f in 'README.txt', 'Perl4LaTeX-Installer.json', 'installed-files.txt') {
        $b = Join-Path $AppDir $f
        if (-not (Test-Path -LiteralPath $b)) { $diffs += "fehlt: $f" }
        elseif ((Get-Sha256 (Join-Path $stageDir $f)) -ne (Get-Sha256 $b)) { $diffs += "abweichend: $f" }
    }
    # Das Upgrade loescht nur, was in installed-files.txt steht. Die Liste muss daher
    # genau die installierten Dateien UND Ordner nennen.
    $listed = @([IO.File]::ReadAllLines((Join-Path $AppDir 'installed-files.txt'), [Text.Encoding]::UTF8))
    $present = @(foreach ($sub in 'licenses', 'perl') {
        $sub
        Get-ChildItem -LiteralPath (Join-Path $AppDir $sub) -Recurse -Force | ForEach-Object { $_.FullName.Substring($AppDir.TrimEnd('\').Length + 1) }
    })
    $diffs += @(Compare-Object $listed $present | ForEach-Object { "Dateiliste $($_.SideIndicator) $($_.InputObject)" })
    if ($diffs.Count) { throw ("Installierter Ordner weicht vom Build ab ($($diffs.Count)): " + (($diffs | Select-Object -First 5) -join '; ')) }
    return "identisch mit Build ($((Get-ChildItem -LiteralPath (Join-Path $AppDir 'perl') -Recurse -File).Count) Perl-Dateien)"
}

function Get-TreeFingerprint([string]$Dir) {
    $lines = Get-ChildItem -LiteralPath $Dir -Recurse -File | Sort-Object FullName | ForEach-Object { "$($_.FullName.Substring($Dir.Length))|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($lines -join "`n"))
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') } finally { $sha.Dispose() }
}

# ===========================================================================
#  Umgebung
# ===========================================================================
$os = Get-CimInstance Win32_OperatingSystem
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isElevated = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$envInfo = [ordered]@{
    'Datum'                   = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
    'Windows'                 = "$($os.Caption) $($os.Version) ($($os.OSArchitecture))"
    'PowerShell'              = $PSVersionTable.PSVersion.ToString()
    'Prozess mit Adminrechten' = $(if ($isElevated) { 'ja (Nachweis "ohne Adminrechte" hier nicht aussagekraeftig)' } else { 'nein' })
    'ANSI-Codepage'           = [Text.Encoding]::Default.CodePage
}

# ===========================================================================
#  Suite: Static
# ===========================================================================
if ($Suite -contains 'Static') {
    Write-Step 'Statische Pruefungen'

    Test-Case 'S1' 'Konfiguration gueltig' 'JSON lesbar, SHA-256/AppId/Version wohlgeformt' {
        Assert-True ($upstream.perl.sha256 -match '^[0-9a-f]{64}$') 'perl.sha256 ungueltig'
        Assert-True ($upstream.compiler.sha256 -match '^[0-9a-f]{64}$') 'compiler.sha256 ungueltig'
        Assert-True ($upstream.innoSetup.sha256 -match '^[0-9a-f]{64}$') 'innoSetup.sha256 ungueltig'
        foreach ($m in $upstream.modules) { Assert-True ($m.sha256 -match '^[0-9a-f]{64}$' -and $m.version) "Modul $($m.name): Angaben ungueltig" }
        Assert-True ($upstream.perl.version -match '^5\.\d*[02468]\.\d+$') 'perl.version ist keine stabile Version'
        Assert-True ($guid -match '^[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}$') 'appId ungueltig'
        Assert-True ($project.version -match '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$') 'version ungueltig'
        Assert-True (@(@($upstream.perl.urls) + @($upstream.compiler.urls) + @($upstream.modules | ForEach-Object { $_.urls }) | Where-Object { $_ -notmatch '^https://' }).Count -eq 0) 'Nicht-HTTPS-URL in upstream.json'
        "Perl $($upstream.perl.version), GCC $($upstream.compiler.version), Projekt $($project.version)"
    } | Out-Null

    Test-Case 'S2' 'PowerShell-Skripte syntaktisch korrekt' 'keine Parserfehler' {
        $n = 0
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Recurse -Filter *.ps1) {
            $tokens = $null; $errors = $null
            [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
            if ($errors.Count -gt 0) { throw "$($f.Name): $($errors[0].Message)" }
            $n++
        }
        "$n Skripte geprueft"
    } | Out-Null

    Test-Case 'S3' 'Kodierung: .ps1/.iss mit Nicht-ASCII-Zeichen haben UTF-8-BOM' 'BOM vorhanden' {
        $bad = @()
        $files = Get-ChildItem -LiteralPath $root -Recurse -File |
            Where-Object { $_.Extension -in @('.ps1', '.iss') -and $_.FullName -notlike "$root\work\*" -and $_.FullName -notlike "$root\dist\*" }
        foreach ($f in $files) {
            $b = [IO.File]::ReadAllBytes($f.FullName)
            $hasBom = $b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF
            $nonAscii = @($b | Where-Object { $_ -gt 127 }).Count -gt 0
            if ($nonAscii -and -not $hasBom) { $bad += $f.Name }
        }
        Assert-True ($bad.Count -eq 0) "ohne BOM: $($bad -join ', ')"
        'ok'
    } | Out-Null

    Test-Case 'S4' 'Lizenzdateien und .gitignore' 'Lizenztexte vorhanden, work/ und dist/ ignoriert' {
        foreach ($f in @('LICENSE') + @(Get-RequiredLicenseFiles | ForEach-Object { "licenses\$_" })) {
            Assert-True (Test-Path -LiteralPath (Join-Path $root $f)) "fehlt: $f"
        }
        $gi = Get-Content -LiteralPath (Join-Path $root '.gitignore') -Raw
        Assert-True ($gi -match '(?m)^/work/' -and $gi -match '(?m)^/dist/') '.gitignore unvollstaendig'
        'ok'
    } | Out-Null

    Test-Case 'S5' 'Pfadvergleich achtet auf Ordnergrenzen' 'perl-alt liegt nicht in perl' {
        Assert-True (Test-PathInside 'C:/x/perl/lib' 'C:\x\perl') 'Unterordner nicht erkannt'
        Assert-True (Test-PathInside 'C:\X\Perl\' 'c:\x\perl') 'gleicher Ordner nicht erkannt'
        Assert-True (-not (Test-PathInside 'C:\x\perl-alt\lib' 'C:\x\perl')) 'Nachbarordner akzeptiert'
        Assert-True (-not (Test-PathInside 'C:\x\perl\..\perl-alt' 'C:\x\perl')) 'Pfad mit .. akzeptiert'
        'ok'
    } | Out-Null
}

# ===========================================================================
#  Suite: Stage (Fehlerbehandlung bei Downloads und beschaedigten Paketen)
# ===========================================================================
if ($Suite -contains 'Stage') {
    Write-Step 'Fehlerbehandlung bei Quellcode und Perl-Paket'
    $goodArchive = Join-Path $root "work\downloads\$($upstream.perl.archiveFileName)"
    $goodPackage = Join-Path $StageDir 'perl'
    $fdir = Join-Path $testsDir 'stage'
    if (-not (Test-Path -LiteralPath $goodArchive) -or -not (Test-Path -LiteralPath $goodPackage)) {
        Skip-Case 'F*' 'Fehlertests' "Quellcode-Archiv oder Staging fehlt. Zuerst build.ps1 ausfuehren."
    } else {
        New-CleanDirectory $fdir | Out-Null

        # Skript in einem eigenen PowerShell-Prozess ausfuehren (gleiche Edition wie dieser)
        function Invoke-Script([string]$Name, [string[]]$ExtraArgs) {
            $psArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot $Name)) + $ExtraArgs
            $r = Invoke-Native -FilePath (Get-Process -Id $PID).Path -Arguments $psArgs -TimeoutSec 600
            # Windows PowerShell bricht die Ausgabe ohne Konsole nach 120 Zeichen um,
            # auch mitten im Wort (z. B. "SHA" / "-256"). Fuer die Meldungspruefung
            # werden diese Umbrueche entfernt; der Text selbst bleibt unveraendert.
            $r | Add-Member -NotePropertyName Flat -NotePropertyValue ($r.Output -replace '\r?\n', '')
            return $r
        }
        function Invoke-Stage([string]$Package, [string[]]$ExtraArgs = @(), [string]$StageName = 'ziel') {
            return Invoke-Script 'stage-perl.ps1' (@('-PackageDir', $Package, '-StageDir', (Join-Path $fdir $StageName), '-WorkDir', (Join-Path $fdir 'work'), '-DownloadDir', (Join-Path $root 'work\downloads')) + $ExtraArgs)
        }
        # build-perl.ps1 mit leerem Download-Ordner und den angegebenen Quellen fuer
        # den Perl-Quellcode. Der Compiler wird bei diesen Tests nie benoetigt.
        function Invoke-BuildWithSource([string[]]$Files) {
            $c = Get-UpstreamConfig
            $c.perl.urls = @($Files | ForEach-Object { ([Uri]$_).AbsoluteUri })
            $c.compiler.urls = @('file:///C:/gibt-es-nicht/compiler.zip')
            $id = [guid]::NewGuid().ToString('N').Substring(0, 8)
            $p = Join-Path $fdir "config-$id.json"
            [IO.File]::WriteAllText($p, ($c | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
            return Invoke-Script 'build-perl.ps1' @('-UpstreamConfig', $p, '-WorkDir', (Join-Path $fdir 'work'), '-DownloadDir', (Join-Path $fdir "downloads-$id"))
        }
        # Kopie des guten Pakets, veraendert durch $Edit. Mit -Relist wird die
        # Dateiliste danach neu geschrieben (Fehler erst durch spaetere Pruefungen erkennbar).
        function New-EditedPackage([string]$Name, [scriptblock]$Edit, [switch]$Relist) {
            $dir = New-CleanDirectory (Join-Path $fdir $Name)
            $pkg = Join-Path $dir 'perl'
            Copy-Item -LiteralPath $goodPackage -Destination $pkg -Recurse
            $list = Join-Path $dir 'files.sha256'
            Write-FileManifest $pkg $list
            & $Edit $pkg
            if ($Relist) { Write-FileManifest $pkg $list }
            return $pkg
        }

        $bad = Join-Path $fdir 'beschaedigt.tar.gz'
        Copy-Item -LiteralPath $goodArchive -Destination $bad
        $fs = [IO.File]::Open($bad, 'Open', 'ReadWrite')
        try { $fs.Position = [long]($fs.Length / 2); $byte = $fs.ReadByte(); $fs.Position--; $fs.WriteByte(($byte + 1) % 256) } finally { $fs.Dispose() }

        Test-Case 'F1' 'Beschaedigter Quellcode (1 Byte veraendert)' 'Abbruch wegen SHA-256' {
            $r = Invoke-BuildWithSource @($bad)
            Assert-True ($r.ExitCode -ne 0) 'beschaedigter Quellcode akzeptiert!'
            Assert-True ($r.Flat -match 'falsche SHA-256' -and $r.Flat -match 'Keine Quelle lieferte') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), Meldung 'falsche SHA-256'"
        } | Out-Null

        Test-Case 'F2' 'Abgeschnittener Quellcode (halber Download)' 'Abbruch wegen Groesse' {
            $short = Join-Path $fdir 'abgeschnitten.tar.gz'
            $bytes = [IO.File]::ReadAllBytes($goodArchive)
            [IO.File]::WriteAllBytes($short, $bytes[0..([int]($bytes.Length / 2))])
            $r = Invoke-BuildWithSource @($short)
            Assert-True ($r.ExitCode -ne 0) 'abgeschnittener Quellcode akzeptiert!'
            Assert-True ($r.Flat -match 'falsche Groesse') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), Meldung 'falsche Groesse'"
        } | Out-Null

        Test-Case 'F3' 'Unvollstaendiges Paket (Perl-DLL fehlt)' 'Abbruch wegen Dateiliste' {
            $pkg = New-EditedPackage 'ohne-dll' { param($p) Remove-Item (Join-Path $p 'bin\perl5*.dll') }
            $r = Invoke-Stage $pkg
            Assert-True ($r.ExitCode -ne 0) 'unvollstaendiges Paket akzeptiert!'
            Assert-True ($r.Flat -match 'fehlende Datei: bin\\perl5') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), Meldung 'fehlende Datei'"
        } | Out-Null

        Test-Case 'F4' 'Unvollstaendiges Paket mit passender Dateiliste' 'Abbruch: Pflichtdatei fehlt' {
            $pkg = New-EditedPackage 'ohne-dll-liste' { param($p) Remove-Item (Join-Path $p 'bin\perl5*.dll') } -Relist
            $r = Invoke-Stage $pkg
            Assert-True ($r.ExitCode -ne 0) 'unvollstaendiges Paket akzeptiert!'
            Assert-True ($r.Flat -match 'Pflichtdatei fehlt: perl\\bin\\perl5') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), Meldung 'Pflichtdatei fehlt'"
        } | Out-Null

        Test-Case 'F5' 'Nachtraeglich veraenderte Datei im Paket' 'Abbruch wegen Dateiliste' {
            $pkg = New-EditedPackage 'veraendert' { param($p) [IO.File]::AppendAllText((Join-Path $p 'lib\strict.pm'), "`n# veraendert`n") }
            $r = Invoke-Stage $pkg
            Assert-True ($r.ExitCode -ne 0) 'veraendertes Paket akzeptiert!'
            Assert-True ($r.Flat -match 'veraenderte Datei: lib\\strict\.pm') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), Meldung 'veraenderte Datei'"
        } | Out-Null

        Test-Case 'F6' 'Falsche Perl-Version in der Konfiguration' 'Abbruch wegen Versionsabweichung' {
            $c = Get-UpstreamConfig
            $c.perl.version = "$($c.perl.version)9"
            $p = Join-Path $fdir 'config-version.json'
            [IO.File]::WriteAllText($p, ($c | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
            $r = Invoke-Stage (New-EditedPackage 'version' { }) @('-UpstreamConfig', $p)
            Assert-True ($r.ExitCode -ne 0) 'falsche Version akzeptiert!'
            Assert-True ($r.Flat -match 'entspricht nicht der Konfiguration') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode)"
        } | Out-Null

        Test-Case 'F7' 'Download-Fallback: erste Quelle liefert falsche Datei' 'zweite Quelle wird verwendet, erste verworfen' {
            $r = Invoke-BuildWithSource @($bad, $goodArchive)
            Assert-True ($r.Flat -match 'falsche SHA-256') 'erste (falsche) Quelle wurde nicht als falsch erkannt'
            Assert-True ($r.Flat -match [regex]::Escape("SHA-256 stimmt: $($upstream.perl.sha256)")) "Fallback fehlgeschlagen: $($r.Output)"
            Assert-True ($r.ExitCode -ne 0 -and $r.Flat -match 'compiler\.zip') 'fehlender Compiler nicht gemeldet'
            'erste Quelle verworfen, zweite akzeptiert; fehlender Compiler gemeldet'
        } | Out-Null

        Test-Case 'F9' 'Modul benoetigt eine DLL, die nicht zu Windows gehoert' 'Abbruch, DLL wird genannt' {
            $pkg = New-EditedPackage 'fremde-dll' { param($p)
                # Importnamen in einem Modul gleich lang ersetzen.
                $latin1 = [Text.Encoding]::GetEncoding(28591)
                $dll = Join-Path $p 'lib\auto\Digest\MD5\MD5.dll'
                $text = $latin1.GetString([IO.File]::ReadAllBytes($dll))
                if (-not $text.Contains('KERNEL32.dll')) { throw 'Importname nicht gefunden' }
                [IO.File]::WriteAllBytes($dll, $latin1.GetBytes($text.Replace('KERNEL32.dll', 'FREMDE99.dll'))) } -Relist
            $r = Invoke-Stage $pkg
            Assert-True ($r.ExitCode -ne 0) 'fremde DLL akzeptiert!'
            Assert-True ($r.Flat -match 'nicht zu Windows gehoeren' -and $r.Flat -match 'fremde99\.dll') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), fremde99.dll gemeldet"
        } | Out-Null

        Test-Case 'F10' 'Modul benoetigt die DLL einer anderen Perl-Version' 'Abbruch, DLL wird genannt' {
            $own = (Get-ChildItem -LiteralPath (Join-Path $goodPackage 'bin') -Filter 'perl5*.dll').Name
            $pkg = New-EditedPackage 'andere-perl-dll' { param($p)
                $latin1 = [Text.Encoding]::GetEncoding(28591)
                $dll = Join-Path $p 'lib\auto\Digest\MD5\MD5.dll'
                $text = $latin1.GetString([IO.File]::ReadAllBytes($dll))
                if (-not $text.Contains($own)) { throw 'Importname nicht gefunden' }
                [IO.File]::WriteAllBytes($dll, $latin1.GetBytes($text.Replace($own, 'perl510.dll'))) } -Relist
            $r = Invoke-Stage $pkg
            Assert-True ($r.ExitCode -ne 0) 'andere Perl-DLL akzeptiert!'
            Assert-True ($r.Flat -match 'nicht zu Windows gehoeren' -and $r.Flat -match 'perl510\.dll') "Unerwartete Fehlermeldung: $($r.Output)"
            "Exit-Code $($r.ExitCode), perl510.dll gemeldet"
        } | Out-Null

        $good = New-EditedPackage 'gut' { }
        Test-Case 'F0' 'Belegtes Staging-Ziel' 'fremde Datei bleibt erhalten' {
            $dir = New-Item -ItemType Directory -Path (Join-Path $fdir 'belegt')
            $note = Join-Path $dir.FullName 'Notiz.txt'
            Set-Content -LiteralPath $note -Value 'behalten'
            $r = Invoke-Stage $good @() 'belegt'
            Assert-True ($r.ExitCode -ne 0 -and $r.Flat -match 'Staging-Markierung') $r.Output
            Assert-True ((Get-Content -LiteralPath $note) -eq 'behalten') 'Notiz verloren'
            'abgelehnt, Datei erhalten'
        } | Out-Null

        Test-Case 'F8' 'Eigener Staging-Ordner in anderer Gross-/Kleinschreibung' 'wird wiederverwendet' {
            $r = Invoke-Stage $good @() 'eigener'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $($r.Output)"
            Assert-True (Test-Path -LiteralPath (Join-Path $fdir 'eigener\.perl4latex-stage')) 'Staging-Markierung fehlt'
            $locked = @(Get-ChildItem -LiteralPath (Join-Path $fdir 'eigener') -Recurse -File -Force | Where-Object IsReadOnly)
            Assert-True ($locked.Count -eq 0) "$($locked.Count) schreibgeschuetzte Dateien im Staging"
            $r = Invoke-Stage $good @() 'EIGENER'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $($r.Output)"
            'wiederverwendet'
        } | Out-Null

        # build.ps1 mit einem Signierbefehl, der scheitert bzw. nichts signiert. Ein
        # vorhandener Installer gleichen Namens muss dabei erhalten bleiben.
        function Test-FailedBuild([string]$SignCommand, [string]$Message) {
            $out = New-CleanDirectory (Join-Path $fdir 'ausgabe')
            $old = Join-Path $out "$($project.appName)-Setup-$($project.version)-perl$($upstream.perl.version)-$($project.architecture).exe"
            Set-Content -LiteralPath $old -Value 'alt'
            Set-Content -LiteralPath "$old.sha256" -Value 'alt-hash'
            $r = Invoke-Script 'build.ps1' @('-SkipStage', '-StageDir', (Join-Path $fdir 'eigener'), '-OutputDir', $out, '-SignToolCommand', $SignCommand, '-ExpectedSigner', 'Testfirma')
            Assert-True ($r.ExitCode -ne 0) 'Build meldet Erfolg!'
            Assert-True ($r.Flat -match $Message) "Unerwartete Fehlermeldung: $($r.Output)"
            Assert-True ((Get-Content -LiteralPath $old) -eq 'alt' -and (Get-Content -LiteralPath "$old.sha256") -eq 'alt-hash') 'vorhandener Installer oder Pruefsumme veraendert'
            Assert-True (@(Get-ChildItem -LiteralPath $out -Force).Count -eq 2) 'Reste des fehlgeschlagenen Builds uebrig'
            'Abbruch, vorhandener Installer und Pruefsumme erhalten'
        }
        Test-Case 'F11' 'Inno Setup scheitert beim erneuten Build' 'Abbruch, vorhandener Installer bleibt' {
            Test-FailedBuild 'cmd.exe /c exit 1 $f' 'Inno Setup meldet einen Fehler'
        } | Out-Null
        Test-Case 'F12' 'Signatur mit nicht vertrauenswuerdigem Zertifikat' 'Abbruch, vorhandener Installer bleibt' {
            # Eine ganz fehlende Signatur lehnt schon Inno Setup ab. Hier wird wirklich
            # signiert, aber mit einem selbst ausgestellten Zertifikat. Es liegt nur als
            # Datei im Testordner, nicht im Zertifikatspeicher von Windows.
            $rsa = [Security.Cryptography.RSA]::Create(2048)
            $req = New-Object Security.Cryptography.X509Certificates.CertificateRequest('CN=Testfirma', $rsa, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
            $usage = New-Object Security.Cryptography.OidCollection
            [void]$usage.Add((New-Object Security.Cryptography.Oid '1.3.6.1.5.5.7.3.3'))   # Codesignatur
            $req.CertificateExtensions.Add((New-Object Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension($usage, $false)))
            $cert = $req.CreateSelfSigned([DateTimeOffset]::Now.AddDays(-1), [DateTimeOffset]::Now.AddDays(1))
            $pfx = Join-Path $fdir 'test.pfx'
            [IO.File]::WriteAllBytes($pfx, $cert.Export('Pfx', 'test'))
            $sign = Join-Path $fdir 'signieren.ps1'
            Set-Content -LiteralPath $sign -Encoding UTF8 -Value @(
                'param([string]$File)'
                "`$c = New-Object Security.Cryptography.X509Certificates.X509Certificate2('$pfx', 'test')"
                '$s = Set-AuthenticodeSignature -LiteralPath $File -Certificate $c -HashAlgorithm SHA256'
                'if (-not $s.SignerCertificate) { exit 1 }')
            Test-FailedBuild "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $sign `$f" 'Signatur des Installers ist nicht gueltig'
        } | Out-Null

        Remove-Item -LiteralPath $fdir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ===========================================================================
#  Suite: Install (Installation, LaTeX, Wiederholung, Upgrade, Deinstallation)
# ===========================================================================
if ($Suite -contains 'Install') {
    if (-not $Installer) {
        $Installer = Get-ChildItem -LiteralPath (Join-Path $root 'dist') -Filter 'Perl4LaTeX-Setup-*.exe' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not $Installer -or -not (Test-Path -LiteralPath $Installer)) { throw 'Kein Installer gefunden. Zuerst scripts\build.ps1 ausfuehren oder -Installer angeben.' }
    $Installer = (Resolve-Path -LiteralPath $Installer).Path
    $expectedPerl = if ((Split-Path -Leaf $Installer) -match '-perl(\d+\.\d+\.\d+)-') { $Matches[1] } else { throw 'Perl-Version nicht aus dem Dateinamen ablesbar' }
    $expectedInstallerVersion = if ((Split-Path -Leaf $Installer) -match '^Perl4LaTeX-Setup-(.+?)-perl') { $Matches[1] } else { '' }
    $envInfo['Installer'] = Split-Path -Leaf $Installer
    $envInfo['Installer-SHA-256'] = Get-Sha256 $Installer

    if (Get-UninstallEntry) {
        throw "Perl4LaTeX ist fuer diesen Benutzer bereits installiert ($((Get-UninstallEntry).InstallLocation)). Die Tests veraendern keine bestehende Installation - bitte zuerst deinstallieren oder in einer Test-VM ausfuehren."
    }

    # --- Sicherung des Benutzer-PATH -------------------------------------------
    $originalPath = Get-UserPathRaw
    $backupFile = Join-Path $testsDir 'path-backup.txt'
    if ($originalPath) { [IO.File]::WriteAllText($backupFile, "$($originalPath.Kind)`r`n$($originalPath.Value)", (New-Object Text.UTF8Encoding $true)) }
    else { [IO.File]::WriteAllText($backupFile, '<kein Path-Wert>', (New-Object Text.UTF8Encoding $true)) }
    Write-Info "Benutzer-PATH gesichert: $backupFile"

    $testRoot = Join-Path $testsDir 'Testordner mit Leerzeichen äöü ß'
    New-CleanDirectory $testRoot | Out-Null
    $appDir = if ($DefaultInstallDir) { Join-Path $env:LOCALAPPDATA $project.appName } else { Join-Path $testRoot 'Perl4LaTeX' }
    $installDirArg = if ($DefaultInstallDir) { $null } else { $appDir }
    $binDir = Join-Path $appDir 'perl\bin'
    if ($DefaultInstallDir -and (Test-Path -LiteralPath $appDir)) { throw "Standardordner existiert bereits: $appDir" }
    $envInfo['Installationsordner'] = $appDir

    try {
        # Ausgangszustand: bestehender PATH mit Sonderfaellen (unexpandierte
        # Variable, abschliessender Backslash, nicht existierender Ordner).
        $fakeEntries = '%USERPROFILE%\perl4latex-test-gibt-es-nicht\;C:\Perl4LaTeX Test\Ordner mit Leerzeichen'
        $baseValue = if ($originalPath -and $originalPath.Value) { "$($originalPath.Value);$fakeEntries" } else { $fakeEntries }
        $baseline = [pscustomobject]@{ Value = $baseValue; Kind = 'ExpandString' }
        Set-UserPathRaw $baseline
        $perlBefore = Resolve-InPath 'perl.exe' (Get-FreshPath)
        $envInfo['Perl vor der Installation im PATH'] = $(if ($perlBefore) { $perlBefore } else { 'keins' })

        if ($Release) {
            $clean = Test-Case 'R1' 'Kein Perl im PATH vor der Installation (System und Benutzer)' 'keins' {
                Assert-True (-not $perlBefore) "Vor der Installation steht bereits ein Perl im PATH: $perlBefore"
                'keins gefunden'
            }
            if (-not $clean) { throw 'Freigabelauf ohne Aussagekraft: Es ist bereits ein anderes Perl im PATH.' }
        }

        # ------------------------------------------------------------------
        Write-Step 'Ungeeignete Zielordner werden abgelehnt'
        if ([Text.Encoding]::Default.CodePage -eq 65001) {
            Skip-Case 'I1' 'Zielordner ausserhalb der ANSI-Codepage' 'System-Codepage ist UTF-8; Einschraenkung gilt hier nicht'
        } else {
            Test-Case 'I1' 'Zielordner mit Zeichen ausserhalb der ANSI-Codepage (Griechisch/Chinesisch)' 'Installation verweigert, nichts installiert' {
                $d = Join-Path $testRoot ("Omega " + [char]0x03A9 + [char]0x03B1 + " " + [char]0x4E2D + [char]0x6587 + '\Perl4LaTeX')
                $r = Invoke-Installer $Installer $d 'nonansi'
                Assert-True ($r.ExitCode -ne 0) 'Installation wurde nicht verweigert'
                Assert-True (-not (Test-Path -LiteralPath (Join-Path $d 'perl'))) 'Dateien wurden trotzdem installiert'
                Assert-True (-not (Get-UninstallEntry)) 'Deinstallationseintrag angelegt'
                Assert-True (Test-PathRawEqual (Get-UserPathRaw) $baseline) 'PATH wurde veraendert'
                "Exit-Code $($r.ExitCode), nichts installiert"
            } | Out-Null
        }
        Test-Case 'I2' 'Zielordner existiert und enthaelt fremde Dateien' 'Installation verweigert, fremde Dateien unberuehrt' {
            $d = Join-Path $testRoot 'Fremder Ordner'
            New-Item -ItemType Directory -Force -Path (Join-Path $d 'perl') | Out-Null
            Set-Content -LiteralPath (Join-Path $d 'perl\wichtig.txt') -Value 'nicht loeschen'
            $r = Invoke-Installer $Installer $d 'foreign'
            Assert-True ($r.ExitCode -ne 0) 'Installation wurde nicht verweigert'
            Assert-True (Test-Path -LiteralPath (Join-Path $d 'perl\wichtig.txt')) 'fremde Datei geloescht!'
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $d 'perl\bin'))) 'Dateien wurden trotzdem installiert'
            Set-Content -LiteralPath (Join-Path $d 'Perl4LaTeX-Installer.json') -Value '{}'
            $r = Invoke-Installer $Installer $d 'foreign-marker'
            Assert-True ($r.ExitCode -ne 0) 'Fremder Ordner allein anhand der Markerdatei akzeptiert'
            Assert-True (Test-Path -LiteralPath (Join-Path $d 'perl\wichtig.txt')) 'fremde Datei geloescht!'
            "Exit-Code $($r.ExitCode), fremde Datei erhalten"
        } | Out-Null
        Test-Case 'I3' 'Zielordner mit Semikolon (PATH-Trennzeichen)' 'Installation verweigert' {
            $d = Join-Path $testRoot 'a;b\Perl4LaTeX'
            $r = Invoke-Installer $Installer $d 'semicolon'
            Assert-True ($r.ExitCode -ne 0) 'Installation wurde nicht verweigert'
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $d 'perl'))) 'Dateien wurden trotzdem installiert'
            "Exit-Code $($r.ExitCode)"
        } | Out-Null

        # ------------------------------------------------------------------
        Write-Step "Erstinstallation nach $appDir"
        $installOk = Test-Case 'I4' 'Stille Installation ohne Administratorrechte' 'Exit-Code 0, nur HKCU-Eintraege' {
            $r = Invoke-Installer $Installer $installDirArg 'install'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode), Log: $($r.Log)"
            $e = Get-UninstallEntry
            Assert-True ($null -ne $e) 'kein Deinstallationseintrag unter HKCU'
            Assert-True (-not (Test-MachineUninstallEntry)) 'Eintrag unter HKLM - Installation war nicht benutzerbezogen'
            Assert-True ($e.InstallLocation.TrimEnd('\') -eq $appDir) "InstallLocation $($e.InstallLocation)"
            if ($expectedInstallerVersion) { Assert-True ($e.DisplayVersion -eq $expectedInstallerVersion) "DisplayVersion $($e.DisplayVersion)" }
            Assert-True ($r.LogText -match 'Selbsttest perl.exe: Ergebnis=1') 'Selbsttest des Installers nicht bestanden'
            $script:FirstInstallLog = $r.LogText
            "Exit-Code 0; '$($e.DisplayName)' $($e.DisplayVersion); Prozess erhoeht: $isElevated"
        }
        if (-not $installOk) { throw 'Erstinstallation fehlgeschlagen - weitere Installationstests sind nicht sinnvoll.' }

        Test-Case 'I5' 'Installierte Dateien entsprechen exakt dem Build' 'gleiche Dateiliste und SHA-256' { Compare-InstalledTree $appDir } | Out-Null

        Test-Case 'I6' 'Benutzer-PATH: Eintrag angehaengt, bestehende Eintraege unveraendert' "PATH = bisheriger Wert + ';' + $binDir" {
            $now = Get-UserPathRaw
            $expected = "$($baseline.Value);$binDir"
            Assert-True ($now.Value -ceq $expected) "PATH ist '$($now.Value)', erwartet '$expected'"
            Assert-True ($now.Kind -eq 'ExpandString') "Registry-Typ $($now.Kind)"
            Assert-True ((Get-StateValue 'PathEntry') -eq $binDir) 'eigener PATH-Eintrag nicht vermerkt'
            'zeichengenau wie erwartet, Typ REG_EXPAND_SZ'
        } | Out-Null

        Test-Case 'I7' 'Erkennung vorhandener Perl-Installationen (Log)' 'Ergebnis der Suche protokolliert' {
            if ($perlBefore) {
                Assert-True ($script:FirstInstallLog -match 'Andere Perl-Installation') 'vorhandenes Perl nicht erkannt'
                "vorhandenes Perl erkannt: $perlBefore"
            } else {
                Assert-True ($script:FirstInstallLog -match 'Keine andere Perl-Installation im PATH gefunden') 'Log-Eintrag fehlt'
                'kein anderes Perl vorhanden und korrekt protokolliert'
            }
        } | Out-Null

        Test-Case 'I8' 'perl -v in neuem Prozess (PATH aus Registry)' "perl.exe aus $binDir, Version $expectedPerl" {
            $r = Invoke-WithFreshPath 'perl.exe' @('-v')
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $($r.Output)"
            $installed = Join-Path $binDir 'perl.exe'
            $first = if ($perlBefore) { $perlBefore } else { $installed }
            Assert-True ($r.Exe -eq $first) "gefundenes perl.exe: $($r.Exe)"
            $v = Invoke-Native -FilePath $installed -Arguments @('-v')
            Assert-True ($v.ExitCode -eq 0 -and $v.Output -match [regex]::Escape("(v$expectedPerl)")) $v.Output
            "PATH: $first, Perl4LaTeX: v$expectedPerl"
        } | Out-Null

        Test-Case 'I9' 'Von Latexmk benoetigte Perl-Module ladbar' 'alle Module aus config\required-perl-modules.txt' {
            $mods = @(Get-Content -LiteralPath (Join-Path $root 'config\required-perl-modules.txt') -Encoding UTF8 | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
            $code = 'my @m; for (@ARGV) { (my $f = "$_.pm") =~ s{::}{/}g; eval { require $f; 1 } or push @m, $_ } print @m ? "MISSING: @m" : "ALL-OK"'
            $r = Invoke-Native -FilePath (Join-Path $binDir 'perl.exe') -Arguments (@('-e', $code) + $mods) -WorkingDirectory $testsDir
            Assert-True ($r.StdOut.Trim() -eq 'ALL-OK') $r.Output
            "$($mods.Count) Module ok"
        } | Out-Null

        Test-Case 'I10' 'Perl kennt seinen tatsaechlichen Ordner (verschiebbar)' 'Konfiguration zeigt auf den Installationsordner' {
            # Perl vergleicht selbst (ANSI-Kodierung), daher Pfad ueber die Umgebung.
            $code = 'use Config; my $w = lc $ENV{P4L_EXPECTED}; for (qw(privlibexp installprefix perlpath)) { (my $v = lc $Config{$_}) =~ tr{/}{\\}; print qq{$_ } unless index($v, $w) == 0 } print Config::config_sh() =~ /PERL4LATEX_ROOT/ ? q{MARKE} : q{FERTIG}'
            $r = Invoke-Native -FilePath (Join-Path $binDir 'perl.exe') -Arguments @('-e', $code) -WorkingDirectory $testsDir -Environment @{ P4L_EXPECTED = (Join-Path $appDir 'perl') }
            Assert-True ($r.StdOut.Trim() -eq 'FERTIG') "falsche Angaben: $($r.Output)"
            'privlibexp, installprefix und perlpath korrekt'
        } | Out-Null

        # ------------------------------------------------------------------
        Write-Step 'MiKTeX / Latexmk / LaTeX'
        $latexmk = Resolve-InPath 'latexmk.exe' (Get-FreshPath)
        if ($SkipLatex -or -not $latexmk) {
            $why = if ($SkipLatex) { '-SkipLatex angegeben' } else { 'latexmk.exe (MiKTeX) nicht im PATH - MiKTeX nicht installiert' }
            if ($RequireLatex -and -not $SkipLatex) { Add-Result 'L0' 'MiKTeX/Latexmk vorhanden (-RequireLatex)' 'FAIL' 'latexmk.exe im PATH' $why }
            foreach ($id in 'L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8') { Skip-Case $id 'LaTeX-Test' $why }
        } else {
            $mx = Invoke-WithFreshPath 'miktex.exe' @('--version')
            $envInfo['MiKTeX'] = ($mx.Output -split "`r?`n" | Select-Object -First 1)
            $docDir = Join-Path $testRoot 'Dokumente äöü mit Leerzeichen'
            New-Item -ItemType Directory -Force -Path $docDir | Out-Null
            Copy-Item -Path (Join-Path $root 'tests\latex\*') -Destination $docDir

            Test-Case 'L1' 'latexmk -v: MiKTeX findet Perl ueber den Benutzer-PATH' 'Exit-Code 0, Latexmk-Version' {
                $r = Invoke-WithFreshPath 'latexmk.exe' @('-v') $docDir
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $($r.Output)"
                Assert-True ($r.Output -match 'Latexmk, John Collins.*Version (\S+)') "Ausgabe: $($r.Output)"
                $script:LatexmkVersion = $Matches[1]
                $envInfo['Latexmk'] = $script:LatexmkVersion
                "Latexmk $($script:LatexmkVersion)"
            } | Out-Null

            if ($perlBefore) { Skip-Case 'L2' 'Latexmk verwendet tatsaechlich Perl4LaTeX' "nicht pruefbar, anderes Perl hat Vorrang: $perlBefore" }
            else { Test-Case 'L2' 'Latexmk verwendet tatsaechlich Perl4LaTeX' "Perl-Interpreter = $binDir\perl.exe" {
                # Latexmk stellt die Konsole auf die ANSI-Codepage um; daher vergleicht
                # Perl selbst $^X mit dem erwarteten Pfad (beide in derselben Kodierung).
                $expectedExe = Join-Path $binDir 'perl.exe'
                $code = 'print STDOUT q{P4L-SAME=}, (lc($^X) eq lc($ENV{P4L_EXPECTED}) ? 1 : 0), qq{\n}'
                $r = Invoke-WithFreshPath 'latexmk.exe' @('-e', $code, '-v') $docDir 300 @{ P4L_EXPECTED = $expectedExe }
                Assert-True ($r.Output -match 'P4L-SAME=([01])') "keine Ausgabe des Interpreters: $($r.Output)"
                Assert-True ($Matches[1] -eq '1') "Latexmk verwendet NICHT $expectedExe"
                "Latexmk laeuft mit $expectedExe"
            } | Out-Null }

            function Invoke-Latexmk([string[]]$Arguments) {
                return Invoke-WithFreshPath 'latexmk.exe' $Arguments $docDir $LatexTimeoutSec
            }
            function Get-LogText([string]$Path) { if (Test-Path -LiteralPath $Path) { return [IO.File]::ReadAllText($Path) } return '' }

            Test-Case 'L3' 'LuaLaTeX: einfaches Dokument, separates Build-Verzeichnis' 'PDF in build\' {
                $r = Invoke-Latexmk @('-lualatex', '-interaction=nonstopmode', '-halt-on-error', '-outdir=build', 'einfach-lualatex.tex')
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $(($r.Output -split "`n" | Select-Object -Last 15) -join "`n")"
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'build\einfach-lualatex.pdf')) 'PDF fehlt'
                Assert-True (-not (Test-Path -LiteralPath (Join-Path $docDir 'einfach-lualatex.pdf'))) 'PDF im Quellordner statt im Build-Ordner'
                'PDF erzeugt'
            } | Out-Null

            Test-Case 'L4' 'LuaLaTeX: Inhaltsverzeichnis und Querverweise' 'PDF, keine undefinierten Referenzen' {
                $r = Invoke-Latexmk @('-lualatex', '-interaction=nonstopmode', '-halt-on-error', '-outdir=build', 'querverweise.tex')
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $(($r.Output -split "`n" | Select-Object -Last 15) -join "`n")"
                $log = Get-LogText (Join-Path $docDir 'build\querverweise.log')
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'build\querverweise.pdf')) 'PDF fehlt'
                Assert-True ($log -notmatch 'There were undefined references|Rerun to get') 'Referenzen nicht aufgeloest'
                $toc = Get-LogText (Join-Path $docDir 'build\querverweise.toc')
                Assert-True ($toc -match 'Ergebnisse') 'Inhaltsverzeichnis leer'
                'PDF, Referenzen und Inhaltsverzeichnis aufgeloest'
            } | Out-Null

            Test-Case 'L5' 'LuaLaTeX: biblatex mit Biber' 'Biber automatisch aufgerufen, Zitate aufgeloest' {
                $r = Invoke-Latexmk @('-lualatex', '-interaction=nonstopmode', '-halt-on-error', '-outdir=build', 'literatur-biber.tex')
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $(($r.Output -split "`n" | Select-Object -Last 15) -join "`n")"
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'build\literatur-biber.bbl')) '.bbl fehlt (Biber nicht gelaufen)'
                $log = Get-LogText (Join-Path $docDir 'build\literatur-biber.log')
                Assert-True ($log -notmatch 'There were undefined citations|Please \(re\)run Biber') 'Zitate nicht aufgeloest'
                $bbl = [IO.File]::ReadAllText((Join-Path $docDir 'build\literatur-biber.bbl'), [Text.Encoding]::UTF8)
                Assert-True ($bbl -match 'Müller') 'Umlaute aus der .bib-Datei fehlen in der .bbl'
                'Biber gelaufen, Zitate aufgeloest, Umlaute korrekt'
            } | Out-Null

            Test-Case 'L6' 'Standardrezept von LaTeX Workshop (pdfLaTeX)' 'PDF und SyncTeX in out\' {
                $r = Invoke-Latexmk @('-synctex=1', '-interaction=nonstopmode', '-file-line-error', '-pdf', '-outdir=out', 'pdflatex-workshop.tex')
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $(($r.Output -split "`n" | Select-Object -Last 15) -join "`n")"
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'out\pdflatex-workshop.pdf')) 'PDF fehlt'
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'out\pdflatex-workshop.synctex.gz')) 'SyncTeX-Datei fehlt'
                'PDF + SyncTeX erzeugt'
            } | Out-Null

            Test-Case 'L7' 'Dateiname mit Umlaut und Leerzeichen' 'PDF erzeugt' {
                Copy-Item -LiteralPath (Join-Path $docDir 'einfach-lualatex.tex') -Destination (Join-Path $docDir 'Übung mit Leerzeichen.tex')
                $r = Invoke-Latexmk @('-lualatex', '-interaction=nonstopmode', '-halt-on-error', '-outdir=build', 'Übung mit Leerzeichen.tex')
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $(($r.Output -split "`n" | Select-Object -Last 15) -join "`n")"
                Assert-True (Test-Path -LiteralPath (Join-Path $docDir 'build\Übung mit Leerzeichen.pdf')) 'PDF fehlt'
                'PDF erzeugt'
            } | Out-Null

            Test-Case 'L8' 'latexindent formatiert ein Dokument (Umlaute, Leerzeichen)' 'eingerueckt, Umlaute erhalten' {
                $name = 'Einrückung prüfen.tex'
                [IO.File]::WriteAllText((Join-Path $docDir $name), "\begin{itemize}`n\item Grüße`n\end{itemize}`n", (New-Object Text.UTF8Encoding $false))
                $r = Invoke-WithFreshPath 'latexindent.exe' @('-s', "-y=defaultIndent: '  '", '-o=formatiert.tex', $name) $docDir $LatexTimeoutSec
                Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode): $($r.Output)"
                $out = [IO.File]::ReadAllText((Join-Path $docDir 'formatiert.tex'), [Text.Encoding]::UTF8)
                Assert-True ($out -match '(?m)^  \\item Grüße') "Unerwartetes Ergebnis: $out"
                'eingerueckt, Umlaute korrekt'
            } | Out-Null
        }

        # ------------------------------------------------------------------
        Write-Step 'Wiederholte Installation und Entfernen veralteter Dateien'
        Test-Case 'U1' 'Wiederholte Installation derselben Version' 'Exit-Code 0, kein doppelter PATH-Eintrag, ein Deinstallationseintrag' {
            $extra = Join-Path $appDir 'perl\lib\EigenesModul.pm'
            Set-Content -LiteralPath $extra -Value '1;'
            $blocked = Invoke-Installer $Installer $installDirArg 'unknown-module'
            Assert-True ($blocked.ExitCode -ne 0) 'Fremdes Modul akzeptiert'
            Assert-True ((Get-Content -LiteralPath $extra) -eq '1;') 'Fremdes Modul verloren'
            Assert-True ($blocked.LogText.Contains($extra)) 'Meldung nennt die fremde Datei nicht'
            Remove-Item -LiteralPath $extra
            # Veraltete Dateien simulieren (wie nach einem Perl-Versionswechsel):
            # Sie stehen in der Dateiliste der "alten" Version, aber nicht im neuen Build.
            $staleFiles = @('perl\lib\Perl4LaTeXVeraltetesModul.pm', 'perl\bin\perl540.dll')
            foreach ($s in $staleFiles) { Set-Content -LiteralPath (Join-Path $appDir $s) -Value 'alt' }
            [IO.File]::AppendAllText((Join-Path $appDir 'installed-files.txt'), ($staleFiles -join "`r`n") + "`r`n")
            $noticed = $false
            try { Compare-InstalledTree $appDir | Out-Null } catch { $noticed = $_.Exception.Message -match 'abweichend: installed-files\.txt' }
            Assert-True $noticed 'Vergleich mit dem Build bemerkt eine abweichende Dateiliste nicht'
            $r = Invoke-Installer $Installer $installDirArg 'reinstall'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            Assert-True ((Get-PathEntryCount (Get-UserPathRaw).Value $binDir) -eq 1) 'PATH-Eintrag doppelt oder fehlend'
            Assert-True ((Get-UserPathRaw).Value -ceq "$($baseline.Value);$binDir") 'PATH veraendert'
            foreach ($s in $staleFiles) { Assert-True (-not (Test-Path -LiteralPath (Join-Path $appDir $s))) "veraltete Datei nicht entfernt: $s" }
            'Fremdes Modul geschuetzt und benannt, veraltete Dateien entfernt'
        } | Out-Null
        Test-Case 'U2' 'Nach Wiederholung: Dateien entsprechen exakt dem Build' 'identisch' { Compare-InstalledTree $appDir } | Out-Null
        Test-Case 'U4' 'Setup nach abgebrochenem Upgrade (Ordner perl fehlt)' 'Exit-Code 0, Dateien entsprechen dem Build' {
            Remove-Item -LiteralPath (Join-Path $appDir 'perl') -Recurse -Force
            $r = Invoke-Installer $Installer $installDirArg 'after-abort'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode), Log: $($r.Log)"
            Assert-True ((Get-PathEntryCount (Get-UserPathRaw).Value $binDir) -eq 1) 'PATH-Eintrag doppelt oder fehlend'
            Compare-InstalledTree $appDir
        } | Out-Null

        # ------------------------------------------------------------------
        if ($PreviousInstaller) {
            Write-Step "Upgrade von $(Split-Path -Leaf $PreviousInstaller)"
            $prevPerl = if ((Split-Path -Leaf $PreviousInstaller) -match '-perl(\d+\.\d+\.\d+)-') { $Matches[1] } else { '?' }
            Test-Case 'U3' "Upgrade: aeltere Version (Perl $prevPerl) installieren, dann aktuelle" 'aktuelle Version aktiv, keine Altdateien, ein Eintrag' {
                $u = Invoke-Uninstaller 'before-upgrade'
                Assert-True $u.Finished 'Deinstallation vor dem Upgrade-Test nicht abgeschlossen'
                $r = Invoke-Installer (Resolve-Path -LiteralPath $PreviousInstaller).Path $installDirArg 'old'
                Assert-True ($r.ExitCode -eq 0) "alte Version: Exit-Code $($r.ExitCode)"
                $v = Invoke-Native -FilePath (Join-Path $binDir 'perl.exe') -Arguments @('-e', 'printf q{%vd}, $^V')
                Assert-True ($v.StdOut.Trim() -eq $prevPerl) "alte Version meldet $($v.StdOut)"
                foreach ($f in 'README.txt', 'Perl4LaTeX-Installer.json', 'licenses\THIRD-PARTY-NOTICES.md') {
                    $text = [IO.File]::ReadAllText((Join-Path $appDir $f), [Text.Encoding]::UTF8)
                    Assert-True ($text.Contains($prevPerl) -and -not $text.Contains($expectedPerl)) "alte Version: $f nennt nicht (nur) Perl $prevPerl"
                }
                $oldEntry = Get-UninstallEntry
                $r = Invoke-Installer $Installer $installDirArg 'upgrade'
                Assert-True ($r.ExitCode -eq 0) "Upgrade: Exit-Code $($r.ExitCode)"
                $e = Get-UninstallEntry
                Assert-True ($e.DisplayVersion -eq $expectedInstallerVersion) "DisplayVersion $($e.DisplayVersion)"
                Assert-True ($e.InstallLocation -eq $oldEntry.InstallLocation) 'Installationsordner hat gewechselt'
                Assert-True ((Get-PathEntryCount (Get-UserPathRaw).Value $binDir) -eq 1) 'PATH-Eintrag doppelt'
                Compare-InstalledTree $appDir | Out-Null
                $v = Invoke-Native -FilePath (Join-Path $binDir 'perl.exe') -Arguments @('-e', 'printf q{%vd}, $^V')
                Assert-True ($v.StdOut.Trim() -eq $expectedPerl) "nach Upgrade: $($v.StdOut)"
                "Upgrade $($oldEntry.DisplayVersion) -> $($e.DisplayVersion), Perl $prevPerl -> $expectedPerl, keine Altdateien"
            } | Out-Null
        } else {
            Skip-Case 'U3' 'Upgrade von aelterer Installer-Version' 'Kein -PreviousInstaller angegeben (Upgrade-Mechanik ist durch U1/U2 abgedeckt)'
        }

        # ------------------------------------------------------------------
        Write-Step 'Andere Perl-Installation vorhanden (z. B. Strawberry Perl)'
        if ($OtherPerlDir) {
            $otherBin = (Resolve-Path -LiteralPath $OtherPerlDir).Path
            $v = Invoke-Native -FilePath (Join-Path $otherBin 'perl.exe') -Arguments @('-e', 'printf q{%vd %s}, $^V, $^O')
            if ($v.ExitCode -ne 0 -or $v.StdOut -notmatch '^5\.') { throw "Kein lauffaehiges Perl in -OtherPerlDir: $($v.Output)" }
            $otherKind = "echte Installation $otherBin, Perl $($v.StdOut.Trim())"
        } else {
            $otherRoot = Join-Path $testRoot 'Anderes Perl (Strawberry-Simulation)'
            robocopy (Join-Path $stageDir 'perl') (Join-Path $otherRoot 'perl') /E /NFL /NDL /NJH /NJS /NP | Out-Null
            $otherBin = Join-Path $otherRoot 'perl\bin'
            $otherKind = "simuliert $otherBin"
        }
        $otherTreeDir = Split-Path -Parent $otherBin
        $otherFingerprint = Get-TreeFingerprint $otherTreeDir
        # Anderes Perl VOR allen Eintraegen in den Benutzer-PATH (wie es z. B. ein
        # anderes Installationsprogramm tun koennte).
        $cur = Get-UserPathRaw
        Test-Case 'P2' 'Anderes Perl hinter Perl4LaTeX' 'kein Vorranghinweis fuer das spaetere Perl' {
            $later = New-Item -ItemType Directory -Path (Join-Path $testRoot 'Later Perl')
            $probe = Join-Path $later.FullName 'perl.exe'
            Copy-Item -LiteralPath (Join-Path $otherBin 'perl.exe') -Destination $probe
            $tail = [pscustomobject]@{ Value = "$($cur.Value);$($later.FullName)"; Kind = $cur.Kind }
            Set-UserPathRaw $tail
            $r = Invoke-Installer $Installer $installDirArg 'otherperl-later'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            Assert-True ($r.LogText -notmatch [regex]::Escape($probe)) 'spaeteres Perl als vorrangig gemeldet'
        } | Out-Null
        $withOther = [pscustomobject]@{ Value = "$otherBin;$($cur.Value)"; Kind = $cur.Kind }
        Set-UserPathRaw $withOther

        Test-Case 'P1' "Installation bei vorhandenem anderen Perl ($otherKind)" 'erkannt und gemeldet, anderes Perl unveraendert und weiterhin vorrangig' {
            $r = Invoke-Installer $Installer $installDirArg 'otherperl'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            Assert-True ($r.LogText -match 'Andere Perl-Installation' -and $r.LogText.ToLowerInvariant().Contains($otherBin.ToLowerInvariant())) 'anderes Perl nicht im Log gemeldet'
            Assert-True ((Get-UserPathRaw).Value -ceq $withOther.Value) 'PATH wurde veraendert'
            Assert-True ((Get-TreeFingerprint $otherTreeDir) -eq $otherFingerprint) 'Dateien des anderen Perl wurden veraendert'
            $found = Resolve-InPath 'perl.exe' (Get-FreshPath)
            $first = Resolve-InPath 'perl.exe' ([Environment]::GetEnvironmentVariable('Path', 'Machine'))
            if (-not $first) { $first = Join-Path $otherBin 'perl.exe' }
            Assert-True ($found -ieq $first) "vorrangiges perl.exe: $found, erwartet: $first"
            'erkannt, nicht veraendert, bleibt vorrangig (dokumentiertes Verhalten)'
        } | Out-Null

        # ------------------------------------------------------------------
        Write-Step 'Deinstallation'
        Set-Content -LiteralPath (Join-Path $appDir 'Eigene Notiz.txt') -Value 'Datei des Benutzers'
        $expectedAfterUninstall = [pscustomobject]@{ Value = $withOther.Value.Substring(0, $withOther.Value.Length - (";$binDir").Length); Kind = $withOther.Kind }

        Test-Case 'D1' 'Stille Deinstallation' 'Deinstallationseintrag und Statusschluessel entfernt' {
            $u = Invoke-Uninstaller 'final'
            Assert-True $u.Finished 'Deinstallationseintrag noch vorhanden'
            Assert-True ($null -eq (Get-StateValue 'PathEntry')) 'Statusschluessel nicht entfernt'
            Assert-True (-not (Test-Path -LiteralPath 'HKCU:\Software\Perl4LaTeX')) 'HKCU\Software\Perl4LaTeX nicht entfernt'
            'ok'
        } | Out-Null
        Test-Case 'D2' 'Nur eigene Dateien entfernt' 'perl\, licenses\, README entfernt; Benutzerdatei bleibt' {
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $appDir 'perl'))) 'perl\ noch vorhanden'
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $appDir 'licenses'))) 'licenses\ noch vorhanden'
            Assert-True (-not (Test-Path -LiteralPath (Join-Path $appDir 'README.txt'))) 'README.txt noch vorhanden'
            Assert-True (Test-Path -LiteralPath (Join-Path $appDir 'Eigene Notiz.txt')) 'Datei des Benutzers wurde geloescht!'
            $rest = @(Get-ChildItem -LiteralPath $appDir -Force | ForEach-Object Name)
            Assert-True ($rest.Count -eq 1) "Uebrig: $($rest -join ', ')"
            'nur die Benutzerdatei ist uebrig'
        } | Out-Null
        Test-Case 'D3' 'PATH nach Deinstallation' 'nur der eigene Eintrag entfernt, Rest zeichengenau erhalten' {
            $now = Get-UserPathRaw
            Assert-True (Test-PathRawEqual $now $expectedAfterUninstall) "PATH ist $(Format-PathRaw $now), erwartet $(Format-PathRaw $expectedAfterUninstall)"
            'zeichengenau wie vor der Installation (inkl. Typ und %VARIABLEN%)'
        } | Out-Null
        Test-Case 'D4' 'Anderes Perl nach Deinstallation unveraendert' 'Dateien und PATH-Eintrag unveraendert' {
            Assert-True ((Get-TreeFingerprint $otherTreeDir) -eq $otherFingerprint) 'Dateien veraendert'
            Assert-True ((Get-PathEntryCount (Get-UserPathRaw).Value $otherBin) -eq 1) 'PATH-Eintrag des anderen Perl fehlt'
            'ok'
        } | Out-Null
        Remove-Item -LiteralPath (Join-Path $appDir 'Eigene Notiz.txt') -Force -ErrorAction SilentlyContinue
        if ((Test-Path -LiteralPath $appDir) -and -not (Get-ChildItem -LiteralPath $appDir -Force)) { Remove-Item -LiteralPath $appDir -Force }

        # ------------------------------------------------------------------
        Write-Step 'Sonderfaelle des Benutzer-PATH'
        Test-Case 'D5' 'PATH-Eintrag war schon vorher (manuell) vorhanden' 'bleibt nach Deinstallation erhalten, nicht doppelt' {
            $manual = [pscustomobject]@{ Value = "$($baseline.Value);$binDir\"; Kind = 'ExpandString' }
            Set-UserPathRaw $manual
            $r = Invoke-Installer $Installer $installDirArg 'manual-entry'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            Assert-True ((Get-UserPathRaw).Value -ceq $manual.Value) 'PATH veraendert (Eintrag doppelt?)'
            $u = Invoke-Uninstaller 'manual-entry'
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
            Assert-True (Test-PathRawEqual (Get-UserPathRaw) $manual) 'manueller Eintrag wurde entfernt'
            'manueller Eintrag unangetastet'
        } | Out-Null
        Test-Case 'D6' 'PATH-Wert endet auf Semikolon' 'nach Deinstallation zeichengenau wiederhergestellt' {
            $semi = [pscustomobject]@{ Value = "$($baseline.Value);"; Kind = 'ExpandString' }
            Set-UserPathRaw $semi
            $r = Invoke-Installer $Installer $installDirArg 'semicolon-end'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            Assert-True ((Get-PathEntryCount (Get-UserPathRaw).Value $binDir) -eq 1) 'Eintrag fehlt'
            $u = Invoke-Uninstaller 'semicolon-end'
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
            Assert-True (Test-PathRawEqual (Get-UserPathRaw) $semi) "PATH ist $(Format-PathRaw (Get-UserPathRaw))"
            'ok'
        } | Out-Null
        Test-Case 'D8' 'REG_SZ und spaeter hinzugefuegter Alias' 'Typ und Alias bleiben erhalten' {
            $literal = [pscustomobject]@{ Value = 'C:\%TEMP%'; Kind = 'String' }
            Set-UserPathRaw $literal
            $r = Invoke-Installer $Installer $installDirArg 'literal'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            $current = Get-UserPathRaw
            Assert-True ($current.Kind -eq 'String') 'Registry-Typ geaendert'
            $aliasPath = "$binDir\"
            Set-UserPathRaw ([pscustomobject]@{ Value = "$($current.Value);$aliasPath"; Kind = 'String' })
            $u = Invoke-Uninstaller 'literal'
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
            $expected = [pscustomobject]@{ Value = "$($literal.Value);$aliasPath"; Kind = 'String' }
            Assert-True (Test-PathRawEqual (Get-UserPathRaw) $expected) 'Alias oder Typ verloren'
        } | Out-Null
        Test-Case 'D9' 'Fehler im Selbsttest' 'Exit-Code 10, PATH bleibt erhalten' {
            Set-UserPathRaw $baseline
            $saved = $env:PERL5OPT
            try {
                $env:PERL5OPT = '-MPerl4LaTeXMissingTestModule'
                $r = Invoke-Installer $Installer $installDirArg 'failed-self-test'
            } finally { $env:PERL5OPT = $saved }
            Assert-True ($r.ExitCode -eq 10) "Exit-Code $($r.ExitCode)"
            Assert-True (Test-PathRawEqual (Get-UserPathRaw) $baseline) 'PATH geaendert'
            $u = Invoke-Uninstaller 'failed-self-test'
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
        } | Out-Null
        Test-Case 'D10' 'PATH laesst sich bei der Deinstallation nicht aendern' 'Fehler im Log, Vermerk bleibt, spaetere Bereinigung gelingt' {
            Set-UserPathRaw $baseline
            $r = Invoke-Installer $Installer $installDirArg 'path-locked'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            $withEntry = Get-UserPathRaw
            # Unerwarteter Registry-Typ: Der Installer darf den Wert nicht anfassen.
            $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
            try {
                $key.SetValue('Path', [string[]]@($withEntry.Value), 'MultiString')
                $u = Invoke-Uninstaller 'path-locked'
                Assert-True ($key.GetValueKind('Path') -eq 'MultiString') 'PATH wurde veraendert'
            } finally { $key.Close(); Set-UserPathRaw $withEntry }
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
            Assert-True ($u.LogText -match 'FEHLER: Benutzer-PATH ist nicht lesbar') 'Fehler nicht protokolliert'
            Assert-True ((Get-StateValue 'PathEntry') -eq $binDir) 'Vermerk ueber den eigenen PATH-Eintrag verloren'
            $r = Invoke-Installer $Installer $installDirArg 'path-unlocked'
            Assert-True ($r.ExitCode -eq 0) "erneute Installation: Exit-Code $($r.ExitCode)"
            $u = Invoke-Uninstaller 'path-unlocked'
            Assert-True $u.Finished 'zweite Deinstallation nicht abgeschlossen'
            Assert-True (Test-PathRawEqual (Get-UserPathRaw) $baseline) "PATH ist $(Format-PathRaw (Get-UserPathRaw))"
            Assert-True (-not (Test-Path -LiteralPath 'HKCU:\Software\Perl4LaTeX')) 'Vermerk nach Bereinigung noch vorhanden'
            'Fehler gemeldet, Vermerk erhalten, Eintrag danach entfernt'
        } | Out-Null
        Test-Case 'D7' 'Benutzer hat (noch) keinen PATH-Wert' 'Wert wird angelegt und bei Deinstallation wieder entfernt' {
            Set-UserPathRaw $null
            $r = Invoke-Installer $Installer $installDirArg 'no-path'
            Assert-True ($r.ExitCode -eq 0) "Exit-Code $($r.ExitCode)"
            $now = Get-UserPathRaw
            Assert-True ($now -and $now.Value -ceq $binDir) "PATH ist $(Format-PathRaw $now)"
            $u = Invoke-Uninstaller 'no-path'
            Assert-True $u.Finished 'Deinstallation nicht abgeschlossen'
            Assert-True ($null -eq (Get-UserPathRaw)) "PATH ist $(Format-PathRaw (Get-UserPathRaw))"
            'angelegt und wieder entfernt'
        } | Out-Null
    } finally {
        # Ausgangszustand exakt wiederherstellen - egal was passiert ist.
        if (Get-UninstallEntry) {
            Write-Warning 'Testinstallation noch vorhanden - wird deinstalliert.'
            try { Invoke-Uninstaller 'cleanup' | Out-Null } catch { Write-Warning $_ }
        }
        Set-UserPathRaw $originalPath
        $restored = Get-UserPathRaw
        if (Test-PathRawEqual $restored $originalPath) {
            Write-Ok 'Urspruenglicher Benutzer-PATH exakt wiederhergestellt.'
            Add-Result 'Z1' 'Urspruenglicher Benutzer-PATH nach den Tests wiederhergestellt' 'PASS' 'identisch mit Sicherung' 'identisch'
        } else {
            Add-Result 'Z1' 'Urspruenglicher Benutzer-PATH nach den Tests wiederhergestellt' 'FAIL' 'identisch mit Sicherung' "Sicherung: $backupFile"
        }
    }
}

# ===========================================================================
#  Bericht
# ===========================================================================
if ($Release) {
    $missing = @($requiredIds | Where-Object { $id = $_; -not @($script:Results | Where-Object { $_.Id -eq $id -and $_.Status -eq 'PASS' }).Count })
    if ($missing.Count) { Add-Result 'R2' 'Freigabelauf vollstaendig' 'FAIL' 'alle Pflichttests bestanden' "nicht nachgewiesen: $($missing -join ', ')" }
    else { Add-Result 'R2' 'Freigabelauf vollstaendig' 'PASS' 'alle Pflichttests bestanden' "$($requiredIds.Count) Pflichttests bestanden" }
}
$pass = @($script:Results | Where-Object Status -eq 'PASS').Count
$fail = @($script:Results | Where-Object Status -eq 'FAIL').Count
$skip = @($script:Results | Where-Object Status -eq 'SKIP').Count
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$report = Join-Path $resultsDir "test-report-$stamp.md"
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine("# Testbericht $stamp").AppendLine()
[void]$sb.AppendLine('## Testumgebung').AppendLine()
foreach ($k in $envInfo.Keys) { [void]$sb.AppendLine("- **${k}:** $($envInfo[$k])") }
[void]$sb.AppendLine().AppendLine("## Ergebnis: $pass bestanden, $fail fehlgeschlagen, $skip uebersprungen").AppendLine()
[void]$sb.AppendLine('| ID | Test | Status | Erwartet | Tatsaechlich |').AppendLine('|---|---|---|---|---|')
foreach ($r in $script:Results) {
    $clean = { param($s) ([string]$s -replace '\|', '/' -replace "`r?`n", ' ').Trim() }
    [void]$sb.AppendLine("| $($r.Id) | $(& $clean $r.Name) | $($r.Status) | $(& $clean $r.Expected) | $(& $clean $r.Actual) |")
}
[IO.File]::WriteAllText($report, $sb.ToString(), (New-Object Text.UTF8Encoding $true))

Write-Step "Ergebnis: $pass bestanden, $fail fehlgeschlagen, $skip uebersprungen"
Write-Info "Bericht: $report"
if ($fail -gt 0) { exit 1 }
exit 0
