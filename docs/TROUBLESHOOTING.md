# Problemlösung

## „perl“ bzw. „latexmk“ wird nicht gefunden

**Meldungen:**
* `perl : Die Benennung "perl" wurde nicht als Name eines Cmdlet … erkannt`
* `MiKTeX could not find the script engine 'perl' which is required to execute 'latexmk'.`
* In VS Code (LaTeX Workshop): `spawn latexmk ENOENT` oder obige MiKTeX-Meldung.

**Ursache (fast immer):** Das Programm wurde **vor** der Installation gestartet und
kennt den geänderten PATH noch nicht. Windows gibt neue Umgebungsvariablen nur an
neu gestartete Programme weiter.

**Lösung:**
1. **Alle** VS-Code-Fenster schließen und VS Code neu starten. (Ein „Reload
   Window“ genügt nicht.)
2. Offene PowerShell-/Eingabeaufforderungsfenster schließen, neues öffnen.
3. Hilft das nicht: abmelden und wieder anmelden (oder Neustart).
4. Prüfen, ob der Eintrag vorhanden ist:
   ```powershell
   [Environment]::GetEnvironmentVariable('Path', 'User') -split ';'
   ```
   Dort muss `…\TLPerl\perl\bin` stehen. Wenn nicht: Installer erneut ausführen.

## Es wird ein anderes Perl verwendet

```powershell
Get-Command perl -All | Select-Object Source
```

Steht dort zuerst z. B. `C:\Strawberry\perl\bin\perl.exe`, wird dieses Perl
verwendet. Das ist **beabsichtigt**: Der Installer deaktiviert keine vorhandenen
Installationen. Meist funktioniert Latexmk auch damit – dann ist nichts zu tun.

Soll stattdessen TLPerl verwendet werden:
* Das andere Perl über **Einstellungen → Apps** deinstallieren, **oder**
* in **Systemsteuerung → System → Erweiterte Systemeinstellungen →
  Umgebungsvariablen** den TLPerl-Eintrag im Benutzer-`Path` nach oben
  verschieben. Achtung: Einträge im **System**-`Path` (unterer Bereich) haben
  immer Vorrang vor dem Benutzer-`Path`; ein dort eingetragenes Perl lässt sich
  nur von einem Administrator verschieben.

Auch Git für Windows kann ein Perl mitbringen (`C:\Program Files\Git\usr\bin`),
wenn bei dessen Installation „Use Git and optional Unix tools from the Command
Prompt“ gewählt wurde.

## Fehlermeldung „Can't locate … in @INC“

* **Umgebungsvariable `PERL5LIB`** (oder `PERLLIB`, `PERL5OPT`) ist gesetzt,
  meist von einer anderen Perl-Installation. Sie lenkt TLPerl auf fremde Module.
  Prüfen: `Get-ChildItem Env:PERL*`. Lösung: Variable in den
  Umgebungsvariablen entfernen (wenn sie nicht mehr gebraucht wird).
* **Installationsordner mit Sonderzeichen:** TLPerl funktioniert nicht in Ordnern
  mit Zeichen, die Windows in der Systemcodepage nicht darstellen kann (z. B.
  griechische, kyrillische oder chinesische Zeichen in einem deutschen Windows).
  Der Installer verhindert das; wählen Sie z. B. `C:\TLPerl`.

## Der Installer lehnt den gewählten Ordner ab

* „…enthält Zeichen, mit denen Perl … nicht umgehen kann“ → siehe oben, anderen
  Ordner wählen (z. B. `C:\TLPerl`).
* „…existiert bereits und enthält andere Dateien“ → Schutz vor dem
  Überschreiben fremder Dateien. Leeren oder neuen Ordner wählen.
* „…enthält eine Datei oder einen Ordner, der nicht zu TLPerl gehört“ → Die
  genannte Datei würde beim Aktualisieren gelöscht. Verschieben Sie sie an einen
  Ort außerhalb des TLPerl-Ordners und starten Sie das Setup erneut.
* „TLPerl ist bereits in einem anderen Ordner installiert“ → den genannten Ordner
  wählen oder TLPerl zuerst über **Einstellungen → Apps** deinstallieren.
* „…enthält eine TLPerl-Installation, die das Setup nicht aktualisieren kann“ →
  TLPerl zuerst über **Einstellungen → Apps** deinstallieren, übrig gebliebene
  Dateien aus dem Ordner verschieben, Setup erneut starten.

## Windows SmartScreen / Virenscanner

* SmartScreen warnt bei unsignierten, selten heruntergeladenen Programmen.
  „Weitere Informationen → Trotzdem ausführen“, nachdem Sie die Herkunft geprüft
  haben (siehe [INSTALLATION.md](INSTALLATION.md)).
* Meldet der Installer am Ende, dass der Selbsttest fehlgeschlagen ist, hat oft
  ein Virenscanner `perl.exe` blockiert (in dessen Quarantäne nachsehen), oder
  `PERL5LIB` bzw. `PERL5OPT` ist gesetzt (siehe „Can't locate …“ oben).
  **Beheben Sie die Ursache und führen Sie den Installer danach erneut aus.**
  Bei einer Erstinstallation steht TLPerl bis dahin nicht im PATH.

## Latexmk läuft, aber Biber fehlt

Biber gehört zu MiKTeX (nicht zu TLPerl). In der MiKTeX Console unter „Pakete“
das Paket `biber` installieren bzw. „Fehlende Pakete automatisch installieren“
aktivieren.

## Protokolldateien

Der Installer schreibt ein Protokoll nach `%TEMP%\Setup Log JJJJ-MM-TT #NNN.txt`.
Es enthält u. a., welche anderen Perl-Installationen gefunden wurden und was am
PATH geändert wurde.
