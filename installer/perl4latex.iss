; =============================================================================
;  Perl4LaTeX-Installer - Inno-Setup-Skript
; =============================================================================
;  Nicht direkt kompilieren, sondern ueber  scripts\build.ps1  bauen.
;  build.ps1 liest config\project.json und das Staging-Ergebnis von
;  stage-perl.ps1 und uebergibt alle Werte als /D-Definitionen an ISCC.
;
;  Benoetigt Inno Setup 7 (Version: siehe config\upstream.json -> innoSetup).
;  Datei muss als UTF-8 MIT BOM gespeichert sein (Umlaute in den Meldungen).
; =============================================================================

#ifndef AppVersion
  #error "AppVersion fehlt. Bitte mit scripts\build.ps1 bauen."
#endif
#ifndef AppGuid
  #error "AppGuid fehlt. Bitte mit scripts\build.ps1 bauen."
#endif
#ifndef StageDir
  #error "StageDir fehlt. Bitte mit scripts\build.ps1 bauen."
#endif
#ifndef MaxRelPathLen
  #define MaxRelPathLen 120
#endif
; Reproduzierbarkeit: Nur mit der in config\upstream.json festgelegten
; Inno-Setup-Version kompilieren (z. B. haben GitHub-Runner eine andere
; Version vorinstalliert).
#ifndef InnoVersionRequired
  #error "InnoVersionRequired fehlt. Bitte mit scripts\build.ps1 bauen."
#endif
#if DecodeVer(Ver, 3) != InnoVersionRequired
  #pragma message "Inno-Setup-Version " + DecodeVer(Ver, 3) + ", festgelegt ist " + InnoVersionRequired
  #error Falsche Inno-Setup-Version (siehe Meldung oben). scripts\install-build-tools.ps1 ausfuehren.
#endif

[Setup]
; Stabile Identitaet: NIE aendern, sonst werden Upgrades nicht mehr erkannt.
AppId={{{#AppGuid}}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion} (Perl {#PerlVersion})
AppPublisher={#AppPublisher}
#if ProjectUrl != ""
AppPublisherURL={#ProjectUrl}
AppSupportURL={#ProjectUrl}
AppUpdatesURL={#ProjectUrl}
#endif
AppComments=Kompaktes Perl {#PerlVersion} fuer Latexmk/MiKTeX
VersionInfoVersion={#AppVersionNumeric}
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersionNumeric}
VersionInfoDescription={#AppName} Setup (Perl {#PerlVersion}, x64)

; --- Nur fuer den aktuellen Benutzer, niemals Administratorrechte ----------
PrivilegesRequired=lowest
DefaultDirName={localappdata}\{#AppName}
UsePreviousAppDir=yes
DisableDirPage=auto
DisableProgramGroupPage=yes
DisableWelcomePage=yes

; --- Plattform: 64-Bit-x64-Programm. Laeuft auch auf ARM64 (Windows 11,
;     x64-Emulation). Ab Windows 10 ist die noetige C-Laufzeit (UCRT) vorhanden.
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0

; --- PATH-Aenderung an laufende Programme melden (WM_SETTINGCHANGE) ----------
ChangesEnvironment=yes

; --- Laufende perl.exe beim Upgrade erkennen (Restart Manager) --------------
CloseApplications=yes
RestartApplications=no

; --- Ausgabe ----------------------------------------------------------------
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=auto
SetupLogging=yes
UninstallDisplayName={#AppName} (Perl {#PerlVersion})

#ifdef SignToolName
; Optionale Code-Signatur (siehe docs/MAINTENANCE.md, Abschnitt Signierung).
SignTool={#SignToolName}
SignedUninstaller=yes
#endif

[Languages]
; Erster Eintrag = Vorgabe, wenn die Windows-Sprache keiner Sprache entspricht.
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[CustomMessages]
en.ErrNonAnsiPath=The selected folder contains characters that Perl cannot handle on this system:%n%n%1%n%nPerl (and therefore Latexmk) only works in folders whose names can be written in the Windows system code page. Please choose a folder with a simpler name, for example:%n%nC:\Perl4LaTeX
de.ErrNonAnsiPath=Der gewählte Ordner enthält Zeichen, mit denen Perl auf diesem System nicht umgehen kann:%n%n%1%n%nPerl (und damit Latexmk) funktioniert nur in Ordnern, deren Name in der Windows-Systemcodepage darstellbar ist. Bitte wählen Sie einen Ordner mit einfacherem Namen, zum Beispiel:%n%nC:\Perl4LaTeX
en.ErrBadChar=The folder name must not contain a semicolon or a percent sign:%n%n%1
de.ErrBadChar=Der Ordnername darf kein Semikolon und kein Prozentzeichen enthalten:%n%n%1
en.ErrTooLong=The folder path is too long (%2 characters, at most %3 allowed):%n%n%1
de.ErrTooLong=Der Ordnerpfad ist zu lang (%2 Zeichen, höchstens %3 erlaubt):%n%n%1
en.ErrNotEmpty=The folder already exists and contains other files:%n%n%1%n%nTo protect your files, Perl4LaTeX can only be installed into an empty folder, a new folder or an existing Perl4LaTeX folder.
de.ErrNotEmpty=Der Ordner existiert bereits und enthält andere Dateien:%n%n%1%n%nZum Schutz Ihrer Dateien kann Perl4LaTeX nur in einen leeren Ordner, einen neuen Ordner oder einen bestehenden Perl4LaTeX-Ordner installiert werden.
en.ReadyPath=The following folder will be added to the PATH of your user account (other entries remain unchanged):
de.ReadyPath=Folgender Ordner wird zum PATH Ihres Benutzerkontos hinzugefügt (alle anderen Einträge bleiben unverändert):
en.OtherPerl=Note: another Perl installation was found. It comes first in the PATH and will therefore continue to be used. It is neither changed nor disabled:
de.OtherPerl=Hinweis: Es wurde bereits eine andere Perl-Installation gefunden. Sie steht im PATH vor Perl4LaTeX und wird deshalb weiterhin verwendet. Sie wird weder verändert noch deaktiviert:
en.PerlEnvVars=Note: the following environment variables are set and may interfere with Perl4LaTeX:
de.PerlEnvVars=Hinweis: Folgende Umgebungsvariablen sind gesetzt und können Perl4LaTeX stören:
en.FinishedText=Perl4LaTeX has been installed successfully.%n%nIMPORTANT: Close Visual Studio Code completely (all windows) and start it again. Also close any open command prompt or PowerShell windows. Only newly started programs will find Perl.%n%nTo check, open a new PowerShell window and type:%n    perl -v%n    latexmk -v
de.FinishedText=Perl4LaTeX wurde erfolgreich installiert.%n%nWICHTIG: Beenden Sie Visual Studio Code vollständig (alle Fenster) und starten Sie es neu. Schließen Sie auch geöffnete Eingabeaufforderungen und PowerShell-Fenster. Nur neu gestartete Programme finden Perl.%n%nZur Kontrolle in einem neuen PowerShell-Fenster eingeben:%n    perl -v%n    latexmk -v
en.FinishedOtherPerl=Another Perl installation comes first in the PATH and will be used by Latexmk:
de.FinishedOtherPerl=Eine andere Perl-Installation steht im PATH vor Perl4LaTeX und wird von Latexmk verwendet:
en.SelfTestFailed=Perl4LaTeX was copied, but the self-test failed: perl.exe could not be started or could not load its modules.%n%nPossible causes: security software blocked the program, or the environment variable PERL5LIB points to another Perl installation.%n%nPlease fix the cause and then run this Setup again. Perl4LaTeX is only added to the PATH after a successful self-test.%n%nSee "Troubleshooting" in the documentation.
de.SelfTestFailed=Perl4LaTeX wurde kopiert, aber der Selbsttest ist fehlgeschlagen: perl.exe konnte nicht gestartet werden oder seine Module nicht laden.%n%nMögliche Ursachen: Eine Sicherheitssoftware hat das Programm blockiert, oder die Umgebungsvariable PERL5LIB verweist auf eine andere Perl-Installation.%n%nBitte beheben Sie die Ursache und führen Sie dieses Setup danach erneut aus. Erst nach einem erfolgreichen Selbsttest wird Perl4LaTeX in den PATH eingetragen.%n%nSiehe „Problemlösung“ in der Anleitung.
en.PathWriteFailed=The PATH of your user account could not be changed. Please add the following folder manually:%n%n%1
de.PathWriteFailed=Der PATH Ihres Benutzerkontos konnte nicht geändert werden. Bitte fügen Sie folgenden Ordner manuell hinzu:%n%n%1
en.UninstallPathFailed=Perl4LaTeX could not remove its entry from the PATH of your user account. Please remove this folder from the PATH manually:%n%n%1
de.UninstallPathFailed=Der Eintrag von Perl4LaTeX konnte nicht aus dem PATH Ihres Benutzerkontos entfernt werden. Bitte entfernen Sie diesen Ordner manuell aus dem PATH:%n%n%1

en.ErrUpgrade=The folder contains a Perl4LaTeX installation that Setup cannot upgrade:%n%n%1%n%nPlease uninstall Perl4LaTeX first (Windows Settings > Apps). Then move any files remaining in this folder to another place and start this Setup again.
de.ErrUpgrade=Der Ordner enthält eine Perl4LaTeX-Installation, die das Setup nicht aktualisieren kann:%n%n%1%n%nBitte deinstallieren Sie Perl4LaTeX zuerst (Windows-Einstellungen > Apps). Verschieben Sie danach übrig gebliebene Dateien aus diesem Ordner an einen anderen Ort und starten Sie dieses Setup erneut.
en.ErrOtherDir=Perl4LaTeX is already installed in another folder:%n%n%1%n%nPlease choose that folder, or uninstall Perl4LaTeX first (Windows Settings > Apps).
de.ErrOtherDir=Perl4LaTeX ist bereits in einem anderen Ordner installiert:%n%n%1%n%nBitte wählen Sie diesen Ordner oder deinstallieren Sie Perl4LaTeX zuerst (Windows-Einstellungen > Apps).
en.ErrExtraFile=The Perl4LaTeX folder contains a file or folder that does not belong to Perl4LaTeX. It would be deleted during the upgrade:%n%n%1%n%nPlease move it to a place outside the Perl4LaTeX folder and start this Setup again. If there are more such files, Setup will report them one after another.
de.ErrExtraFile=Der Perl4LaTeX-Ordner enthält eine Datei oder einen Ordner, der nicht zu Perl4LaTeX gehört. Beim Aktualisieren würde er gelöscht:%n%n%1%n%nBitte verschieben Sie ihn an einen Ort außerhalb des Perl4LaTeX-Ordners und starten Sie dieses Setup erneut. Gibt es weitere solche Dateien, meldet das Setup sie nacheinander.

[InstallDelete]
; Vor jeder (Neu-)Installation bzw. jedem Upgrade den kompletten Perl-Ordner
; entfernen, damit keine Dateien einer aelteren Perl-Version uebrig bleiben.
; CheckInstallDir prueft Installationsort und Inhalt gegen die alte Dateiliste.
Type: filesandordirs; Name: "{app}\perl"
Type: filesandordirs; Name: "{app}\licenses"

[Files]
; Dateiliste zuerst: Wird ein Upgrade mittendrin abgebrochen, passt sie bereits
; zu den neuen Dateien, und das Setup kann einfach erneut ausgefuehrt werden.
Source: "{#StageDir}\installed-files.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#StageDir}\perl\*"; DestDir: "{app}\perl"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\licenses\*"; DestDir: "{app}\licenses"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#StageDir}\README.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#StageDir}\Perl4LaTeX-Installer.json"; DestDir: "{app}"; Flags: ignoreversion

[UninstallDelete]
; Nur leere Ordner entfernen - niemals fremde Dateien.
Type: dirifempty; Name: "{app}"

[Code]
const
  { Hier merkt sich der Installer, welchen PATH-Eintrag ER SELBST hinzugefuegt hat. }
  StateKey = 'Software\Perl4LaTeX\Installer';
  UserEnvKey = 'Environment';
  MachineEnvKey = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment';
  MarkerFile = 'Perl4LaTeX-Installer.json';
  MaxPathChars = 259;

var
  OtherPerls: String;    { gefundene fremde perl.exe im PATH, je Zeile eine }
  PerlEnvVars: String;   { gesetzte PERL5LIB/PERLLIB/PERL5OPT }
  SeenOwnBin: Boolean;
  SetupProblem: String;
  ExtraFile: String;     { erste Datei im Zielordner, die nicht zu Perl4LaTeX gehoert }

{ ---------------------------------------------------------------------------
  Hilfsfunktionen fuer PATH-Listen
  --------------------------------------------------------------------------- }

{ Ersetzt %NAME% durch den Wert der Umgebungsvariablen (unbekannte bleiben stehen). }
function ExpandEnvVars(const S: String): String;
var
  Rest, Name, Value: String;
  P, Q: Integer;
begin
  Result := '';
  Rest := S;
  while True do
  begin
    P := Pos('%', Rest);
    if P = 0 then Break;
    Q := Pos('%', Copy(Rest, P + 1, Length(Rest)));
    if Q = 0 then Break;
    Name := Copy(Rest, P + 1, Q - 1);
    Value := '';
    if Name <> '' then Value := GetEnv(Name);
    if Value <> '' then
      Result := Result + Copy(Rest, 1, P - 1) + Value
    else
      Result := Result + Copy(Rest, 1, P + Q);
    Rest := Copy(Rest, P + Q + 1, Length(Rest));
  end;
  Result := Result + Rest;
end;

{ Vergleichsform eines PATH-Eintrags: ohne Anfuehrungszeichen, expandiert,
  ohne abschliessende Backslashes, klein geschrieben. }
function NormalizeDir(const S: String): String;
begin
  Result := Trim(S);
  if (Length(Result) >= 2) and (Copy(Result, 1, 1) = '"') and (Copy(Result, Length(Result), 1) = '"') then
    Result := Copy(Result, 2, Length(Result) - 2);
  Result := Trim(ExpandEnvVars(Result));
  while (Length(Result) > 3) and (Copy(Result, Length(Result), 1) = '\') do
    SetLength(Result, Length(Result) - 1);
  Result := AnsiLowercase(Result);
end;

{ Zerlegt eine PATH-Liste an ';'. Leere Eintraege bleiben erhalten. }
function SplitPathList(const S: String): TArrayOfString;
var
  I, Start, N: Integer;
  AtEnd: Boolean;
begin
  N := 0;
  Start := 1;
  SetArrayLength(Result, 0);
  for I := 1 to Length(S) + 1 do
  begin
    AtEnd := (I > Length(S));
    if not AtEnd then
      AtEnd := (S[I] = ';');
    if AtEnd then
    begin
      SetArrayLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      N := N + 1;
      Start := I + 1;
    end;
  end;
end;

function PathListContains(const PathValue, Dir: String): Boolean;
var
  Parts: TArrayOfString;
  I: Integer;
  Wanted: String;
begin
  Result := False;
  Wanted := NormalizeDir(Dir);
  Parts := SplitPathList(PathValue);
  for I := 0 to GetArrayLength(Parts) - 1 do
    if (Trim(Parts[I]) <> '') and (NormalizeDir(Parts[I]) = Wanted) then
    begin
      Result := True;
      Exit;
    end;
end;

{ Entfernt einen wortgleichen Eintrag. Alle anderen Eintraege bleiben
  zeichengenau (inkl. Reihenfolge und unexpandierter %VARIABLEN%) erhalten. }
function RemoveFromPathList(const PathValue, Dir: String): String;
var
  Parts: TArrayOfString;
  I: Integer;
  First, Removed: Boolean;
begin
  Result := '';
  First := True;
  Removed := False;
  Parts := SplitPathList(PathValue);
  for I := 0 to GetArrayLength(Parts) - 1 do
  begin
    if (not Removed) and (Parts[I] = Dir) then begin
      Removed := True;
      Continue;
    end;
    if not First then Result := Result + ';';
    Result := Result + Parts[I];
    First := False;
  end;
end;

{ ---------------------------------------------------------------------------
  Pruefung des Zielordners
  --------------------------------------------------------------------------- }

{ True, wenn S verlustfrei in der Windows-ANSI-Codepage darstellbar ist.
  Perl4LaTeX ermittelt seine Modulpfade (@INC) ueber ANSI-Funktionen; bei anderen
  Zeichen findet Perl seine eigenen Module nicht mehr (getestet). }
function IsAnsiRepresentable(const S: String): Boolean;
var
  A: AnsiString;
  Back: String;
begin
  A := S;
  Back := A;
  Result := (Back = S);
end;

function IsDirEmpty(const Dir: String): Boolean;
var
  FindRec: TFindRec;
begin
  Result := False;
  if not FindFirst(AddBackslash(Dir) + '*', FindRec) then Exit;
  Result := True;
  try
    repeat
      if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
      begin
        Result := False;
        Exit;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

function Attributes(Path: String): Cardinal;
  external 'GetFileAttributesW@kernel32.dll stdcall';

{ True, wenn unterhalb von Rel nur Dateien/Ordner aus der Dateiliste liegen.
  Sonst steht der erste unbekannte Pfad in ExtraFile. }
function KnownTree(const Base, Rel: String; Known: TStringList): Boolean;
var
  F: TFindRec;
  Dir: String;
  Attr: Cardinal;
begin
  Result := False;
  Dir := AddBackslash(Base) + Rel;
  ExtraFile := Dir;
  if Known.IndexOf(Rel) < 0 then Exit;
  Attr := Attributes(Dir);
  if Attr = $FFFFFFFF then Exit;
  if (Attr and $400) <> 0 then Exit;
  Result := True;
  if (Attr and $10) = 0 then Exit;
  if not FindFirst(AddBackslash(Dir) + '*', F) then begin Result := False; Exit; end;
  try
    repeat
      if (F.Name <> '.') and (F.Name <> '..') then
        if not KnownTree(Base, Rel + '\' + F.Name, Known) then begin Result := False; Exit; end;
    until not FindNext(F);
  finally
    FindClose(F);
  end;
end;

{ Fehlt der Ordner ganz (z. B. nach einem abgebrochenen Upgrade), kann nichts
  Fremdes geloescht werden. }
function MissingOrKnown(const Base, Rel: String; Known: TStringList): Boolean;
var
  Dir: String;
begin
  Dir := AddBackslash(Base) + Rel;
  Result := (not DirExists(Dir)) and (not FileExists(Dir));
  if not Result then Result := KnownTree(Base, Rel, Known);
end;

function CanUpgrade(const Dir: String): Boolean;
var
  Known: TStringList;
begin
  Result := False;
  ExtraFile := '';
  if (Attributes(Dir) and $400) <> 0 then Exit;
  Known := TStringList.Create;
  try
    Known.LoadFromFile(AddBackslash(Dir) + 'installed-files.txt');
    Known.Sorted := True;
    Result := MissingOrKnown(Dir, 'perl', Known) and MissingOrKnown(Dir, 'licenses', Known);
  except
    Result := False;
  end;
  Known.Free;
end;

{ Liefert '' wenn der Ordner geeignet ist, sonst eine Fehlermeldung. }
function CheckInstallDir(const Dir: String): String;
var
  Limit: Integer;
  Previous: String;
begin
  Result := '';
  if (Pos(';', Dir) > 0) or (Pos('%', Dir) > 0) then
  begin
    Result := FmtMessage(CustomMessage('ErrBadChar'), [Dir]);
    Exit;
  end;
  if not IsAnsiRepresentable(Dir) then
  begin
    Result := FmtMessage(CustomMessage('ErrNonAnsiPath'), [Dir]);
    Exit;
  end;
  Limit := MaxPathChars - 1 - {#MaxRelPathLen};
  if Length(Dir) > Limit then
  begin
    Result := FmtMessage(CustomMessage('ErrTooLong'), [Dir, IntToStr(Length(Dir)), IntToStr(Limit)]);
    Exit;
  end;
  if RegQueryStringValue(HKCU, StateKey, 'InstallDir', Previous) and (CompareText(Previous, Dir) <> 0) then
  begin
    Result := FmtMessage(CustomMessage('ErrOtherDir'), [Previous]);
    Exit;
  end;
  if DirExists(Dir) and (not IsDirEmpty(Dir)) then
  begin
    if not FileExists(AddBackslash(Dir) + MarkerFile) then
      Result := FmtMessage(CustomMessage('ErrNotEmpty'), [Dir])
    else if CompareText(Previous, Dir) <> 0 then
      Result := FmtMessage(CustomMessage('ErrUpgrade'), [Dir])
    else if not CanUpgrade(Dir) then
    begin
      if ExtraFile <> '' then
        Result := FmtMessage(CustomMessage('ErrExtraFile'), [ExtraFile])
      else
        Result := FmtMessage(CustomMessage('ErrUpgrade'), [Dir]);
    end;
    Exit;
  end;
end;

{ ---------------------------------------------------------------------------
  Erkennung vorhandener Perl-Installationen
  --------------------------------------------------------------------------- }

function OurBinDir(): String;
begin
  Result := AddBackslash(WizardDirValue) + 'perl\bin';
end;

procedure ScanPathForPerl(const PathValue: String);
var
  Parts: TArrayOfString;
  I: Integer;
  D, Exe: String;
begin
  Parts := SplitPathList(PathValue);
  for I := 0 to GetArrayLength(Parts) - 1 do
  begin
    if Trim(Parts[I]) = '' then Continue;
    if NormalizeDir(Parts[I]) = NormalizeDir(OurBinDir()) then SeenOwnBin := True;
    if SeenOwnBin then Exit;
    D := Trim(Parts[I]);
    if (Length(D) >= 2) and (Copy(D, 1, 1) = '"') then D := Copy(D, 2, Length(D) - 2);
    Exe := AddBackslash(ExpandEnvVars(D)) + 'perl.exe';
    if FileExists(Exe) and (Pos(AnsiLowercase(Exe), AnsiLowercase(OtherPerls)) = 0) then
      OtherPerls := OtherPerls + Exe + #13#10;
  end;
end;

procedure DetectExistingPerl();
var
  Value: String;
begin
  SeenOwnBin := False;
  OtherPerls := '';
  PerlEnvVars := '';
  { Reihenfolge wie bei Windows: zuerst System-PATH, dann Benutzer-PATH. }
  if RegQueryStringValue(HKLM, MachineEnvKey, 'Path', Value) then ScanPathForPerl(Value);
  if RegQueryStringValue(HKCU, UserEnvKey, 'Path', Value) then ScanPathForPerl(Value);
  if GetEnv('PERL5LIB') <> '' then PerlEnvVars := PerlEnvVars + 'PERL5LIB=' + GetEnv('PERL5LIB') + #13#10;
  if GetEnv('PERLLIB') <> '' then PerlEnvVars := PerlEnvVars + 'PERLLIB=' + GetEnv('PERLLIB') + #13#10;
  if GetEnv('PERL5OPT') <> '' then PerlEnvVars := PerlEnvVars + 'PERL5OPT=' + GetEnv('PERL5OPT') + #13#10;
  if OtherPerls <> '' then Log('Andere Perl-Installation(en) im PATH gefunden:' + #13#10 + OtherPerls)
  else Log('Keine andere Perl-Installation im PATH gefunden.');
  if PerlEnvVars <> '' then Log('Perl-Umgebungsvariablen gesetzt:' + #13#10 + PerlEnvVars);
end;

function Indent(const S, Space: String): String;
begin
  Result := S;
  StringChangeEx(Result, #13#10, #13#10 + Space, True);
  Result := Space + Trim(Result);
end;

{ ---------------------------------------------------------------------------
  PATH des Benutzers aendern
  --------------------------------------------------------------------------- }

function RegGetValueType(Key: NativeInt; SubKey, Name: String; Flags: Cardinal;
  var Kind: Cardinal; Data: NativeInt; var Size: Cardinal): Longint;
  external 'RegGetValueW@advapi32.dll stdcall';

function WriteUserPath(const Value: String): Boolean;
var
  Kind, Size: Cardinal;
  Status: Longint;
begin
  Size := 0;
  Kind := 0;
  Status := RegGetValueType(-2147483647, UserEnvKey, 'Path', $1000FFFF, Kind, 0, Size);
  if (Status = 0) and (Kind = 1) then
    Result := RegWriteStringValue(HKCU, UserEnvKey, 'Path', Value)
  else if (Status = 2) or ((Status = 0) and (Kind = 2)) then
    Result := RegWriteExpandStringValue(HKCU, UserEnvKey, 'Path', Value)
  else Result := False;
end;

{ Liefert False, wenn der eigene Eintrag moeglicherweise noch im PATH steht. }
function RemoveRecordedPathEntry(const Entry: String): Boolean;
var
  OldPath, NewPath: String;
  Created, Kind, Size: Cardinal;
begin
  Result := True;
  if Entry = '' then Exit;
  if not RegQueryStringValue(HKCU, UserEnvKey, 'Path', OldPath) then
  begin
    { Nur wenn der Wert nicht existiert (Status 2), ist nichts zu tun. Sonst ist er
      nicht lesbar: Zugriff verweigert oder unerwarteter Registry-Typ. }
    Size := 0;
    Kind := 0;
    Result := RegGetValueType(-2147483647, UserEnvKey, 'Path', $1000FFFF, Kind, 0, Size) = 2;
    if not Result then Log('FEHLER: Benutzer-PATH ist nicht lesbar; eigener Eintrag nicht entfernt: ' + Entry);
    Exit;
  end;
  NewPath := RemoveFromPathList(OldPath, Entry);
  if NewPath = OldPath then
  begin
    Log('PATH enthaelt den eigenen Eintrag nicht (mehr); keine Aenderung.');
    Exit;
  end;
  if (NewPath = '') and RegQueryDWordValue(HKCU, StateKey, 'PathValueCreated', Created) and (Created = 1) then
  begin
    Result := RegDeleteValue(HKCU, UserEnvKey, 'Path');
    if Result then
      Log('Benutzer-PATH war vor der Installation nicht vorhanden und wurde wieder entfernt.')
    else
      Log('FEHLER: Benutzer-PATH konnte nicht entfernt werden: ' + Entry);
  end
  else
  begin
    Result := WriteUserPath(NewPath);
    if Result then
      Log('Eigenen Eintrag aus dem Benutzer-PATH entfernt: ' + Entry)
    else
      Log('FEHLER: Eigener Eintrag konnte nicht aus dem Benutzer-PATH entfernt werden: ' + Entry);
  end;
end;

procedure AddOwnPathEntry();
var
  Dir, OldPath, NewPath, Recorded: String;
  Existed: Boolean;
begin
  Dir := ExpandConstant('{app}\perl\bin');

  { Falls eine fruehere Installation einen ANDEREN Ordner eingetragen hat
    (z. B. Installation mit /DIR an einen neuen Ort), diesen zuerst entfernen. }
  if RegQueryStringValue(HKCU, StateKey, 'PathEntry', Recorded) and (NormalizeDir(Recorded) <> NormalizeDir(Dir)) then
  begin
    if not RemoveRecordedPathEntry(Recorded) then
    begin
      { Vermerk behalten, damit der alte Eintrag spaeter entfernt werden kann. }
      SetupProblem := FmtMessage(CustomMessage('PathWriteFailed'), [Dir]);
      SuppressibleMsgBox(SetupProblem, mbError, MB_OK, IDOK);
      Exit;
    end;
    RegDeleteValue(HKCU, StateKey, 'PathEntry');
  end;

  Existed := RegQueryStringValue(HKCU, UserEnvKey, 'Path', OldPath);
  if not Existed then OldPath := '';

  if PathListContains(OldPath, Dir) then
  begin
    { Schon vorhanden (Reinstallation/Upgrade oder manuell eingetragen).
      Nichts aendern. Nur wenn WIR ihn eingetragen hatten, bleibt er vermerkt. }
    Log('Benutzer-PATH enthaelt den Ordner bereits: ' + Dir);
    Exit;
  end;

  { Anhaengen, damit vorhandene Perl-Installationen ihren Vorrang behalten.
    Endet der Wert auf ';', wird ';' wieder angehaengt, damit die
    Deinstallation den urspruenglichen Wert zeichengenau wiederherstellt. }
  if OldPath = '' then
    NewPath := Dir
  else if Copy(OldPath, Length(OldPath), 1) = ';' then
    NewPath := OldPath + Dir + ';'
  else
    NewPath := OldPath + ';' + Dir;

  if not WriteUserPath(NewPath) then
  begin
    Log('FEHLER: Benutzer-PATH konnte nicht geschrieben werden.');
    SetupProblem := FmtMessage(CustomMessage('PathWriteFailed'), [Dir]);
    SuppressibleMsgBox(SetupProblem, mbError, MB_OK, IDOK);
    Exit;
  end;
  RegWriteStringValue(HKCU, StateKey, 'PathEntry', Dir);
  if not Existed then RegWriteDWordValue(HKCU, StateKey, 'PathValueCreated', 1);
  Log('Zum Benutzer-PATH hinzugefuegt: ' + Dir);
end;

{ ---------------------------------------------------------------------------
  Selbsttest nach dem Kopieren
  --------------------------------------------------------------------------- }

function RunSelfTest(): Boolean;
var
  RC: Integer;
begin
  Result := Exec(ExpandConstant('{app}\perl\bin\perl.exe'),
                 '-MCwd -MEncode -MDigest::MD5 -MTime::HiRes -MWin32 -e "exit 0"',
                 ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, RC);
  Result := Result and (RC = 0);
  Log('Selbsttest perl.exe: Ergebnis=' + IntToStr(Ord(Result)) + ', Exit-Code=' + IntToStr(RC));
end;

{ ---------------------------------------------------------------------------
  Inno-Setup-Ereignisse
  --------------------------------------------------------------------------- }

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Err: String;
begin
  Result := True;
  if CurPageID = wpSelectDir then
  begin
    Err := CheckInstallDir(WizardDirValue);
    if Err <> '' then
    begin
      { Suppressible: bei /SUPPRESSMSGBOXES (stille Installation) darf kein
        Fenster auf eine Eingabe warten. }
      SuppressibleMsgBox(Err, mbError, MB_OK, IDOK);
      Result := False;
    end;
  end;
end;

{ Wird auch bei stiller Installation aufgerufen: letzte Sicherung. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := CheckInstallDir(WizardDirValue);
  if Result <> '' then Log('Zielordner abgelehnt: ' + Result);
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
begin
  DetectExistingPerl();
  Result := MemoDirInfo + NewLine + NewLine + CustomMessage('ReadyPath') + NewLine + Space + OurBinDir();
  if OtherPerls <> '' then
    Result := Result + NewLine + NewLine + CustomMessage('OtherPerl') + NewLine + Indent(OtherPerls, Space);
  if PerlEnvVars <> '' then
    Result := Result + NewLine + NewLine + CustomMessage('PerlEnvVars') + NewLine + Indent(PerlEnvVars, Space);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    DetectExistingPerl();
    RegWriteStringValue(HKCU, StateKey, 'InstallDir', ExpandConstant('{app}'));
    if RunSelfTest() then AddOwnPathEntry()
    else begin
      SetupProblem := CustomMessage('SelfTestFailed');
      SuppressibleMsgBox(SetupProblem, mbError, MB_OK, IDOK);
    end;
  end;
end;

function GetCustomSetupExitCode(): Integer;
begin
  if SetupProblem <> '' then Result := 10 else Result := 0;
end;

procedure CurPageChanged(CurPageID: Integer);
var
  Text: String;
begin
  if CurPageID = wpFinished then
  begin
    Text := CustomMessage('FinishedText');
    if SetupProblem <> '' then Text := SetupProblem
    else if OtherPerls <> '' then
      Text := Text + #13#10#13#10 + CustomMessage('FinishedOtherPerl') + #13#10 + Trim(OtherPerls);
    WizardForm.FinishedLabel.Caption := Text;
    WizardForm.FinishedLabel.AdjustHeight();
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Entry: String;
  Removed: Boolean;
begin
  if CurUninstallStep = usUninstall then
  begin
    { Nur den Eintrag entfernen, den der Installer nachweislich selbst
      hinzugefuegt hat. Manuell angelegte Eintraege bleiben bestehen. }
    Removed := True;
    if RegQueryStringValue(HKCU, StateKey, 'PathEntry', Entry) then
      Removed := RemoveRecordedPathEntry(Entry)
    else
      Log('Kein vom Installer angelegter PATH-Eintrag vermerkt; PATH bleibt unveraendert.');
    if not Removed then
    begin
      { Vermerk ueber den PATH-Eintrag behalten: Eine erneute Installation und
        Deinstallation kann ihn dann noch entfernen. }
      RegDeleteValue(HKCU, StateKey, 'InstallDir');
      SuppressibleMsgBox(FmtMessage(CustomMessage('UninstallPathFailed'), [Entry]), mbError, MB_OK, IDOK);
      Exit;
    end;
    RegDeleteKeyIncludingSubkeys(HKCU, StateKey);
    RegDeleteKeyIfEmpty(HKCU, 'Software\Perl4LaTeX');
  end;
end;
