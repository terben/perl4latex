# Problemlösung

## Welches Programm fehlt: Latexmk oder Perl?

Öffnen Sie ein **neues** PowerShell-Fenster und geben Sie beide Befehle ein:

```powershell
Get-Command latexmk
Get-Command perl
```

| Ergebnis | Typische Meldung | Weiter bei |
|---|---|---|
| `latexmk` wird nicht gefunden | `spawn latexmk ENOENT` in VS Code | „Latexmk wird nicht gefunden“ |
| `perl` wird nicht gefunden | `MiKTeX could not find the script engine 'perl' which is required to execute 'latexmk'.` | „Perl wird nicht gefunden“ |
| beide werden gefunden, nur VS Code meldet einen Fehler | eine der beiden Meldungen | **alle** VS-Code-Fenster schließen und VS Code neu starten |

## Latexmk wird nicht gefunden

Latexmk gehört zu **MiKTeX**. Perl4LaTeX neu zu installieren hilft hier nicht.

1. Ist MiKTeX installiert? Wenn nicht: <https://miktex.org/download>.
2. In der MiKTeX Console unter „Pakete“ nach `latexmk` suchen und es installieren.
3. Alle VS-Code- und PowerShell-Fenster schließen und neu öffnen. Hilft das nicht:
   abmelden und wieder anmelden.

## Perl wird nicht gefunden

**Weitere Meldung:** `perl : Die Benennung "perl" wurde nicht als Name eines Cmdlet … erkannt`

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
   Dort muss `…\Perl4LaTeX\perl\bin` stehen. Wenn nicht: Installer erneut ausführen.

## Es wird ein anderes Perl verwendet

```powershell
Get-Command perl -All | Select-Object Source
```

Steht dort zuerst z. B. `C:\Strawberry\perl\bin\perl.exe`, wird dieses Perl
verwendet. Das ist **beabsichtigt**: Der Installer deaktiviert keine vorhandenen
Installationen. Meist funktioniert Latexmk auch damit – dann ist nichts zu tun.

Soll stattdessen Perl4LaTeX verwendet werden:
* Das andere Perl über **Einstellungen → Apps** deinstallieren, **oder**
* in **Systemsteuerung → System → Erweiterte Systemeinstellungen →
  Umgebungsvariablen** den Perl4LaTeX-Eintrag im Benutzer-`Path` nach oben
  verschieben. Achtung: Einträge im **System**-`Path` (unterer Bereich) haben
  immer Vorrang vor dem Benutzer-`Path`; ein dort eingetragenes Perl lässt sich
  nur von einem Administrator verschieben.

Auch Git für Windows kann ein Perl mitbringen (`C:\Program Files\Git\usr\bin`),
wenn bei dessen Installation „Use Git and optional Unix tools from the Command
Prompt“ gewählt wurde.

## Fehlermeldung „Can't locate … in @INC“

* **Umgebungsvariable `PERL5LIB`** (oder `PERLLIB`, `PERL5OPT`) ist gesetzt,
  meist von einer anderen Perl-Installation. Sie lenkt Perl4LaTeX auf fremde Module.
  Prüfen: `Get-ChildItem Env:PERL*`. Lösung: Variable in den
  Umgebungsvariablen entfernen (wenn sie nicht mehr gebraucht wird).
* **Installationsordner mit Sonderzeichen:** Perl4LaTeX funktioniert nicht in Ordnern
  mit Zeichen, die Windows in der Systemcodepage nicht darstellen kann (z. B.
  griechische, kyrillische oder chinesische Zeichen in einem deutschen Windows).
  Der Installer verhindert das; wählen Sie z. B. `C:\Perl4LaTeX`.

## Formatieren mit latexindent

Perl4LaTeX enthält die Module, die **latexindent** braucht. In LaTeX Workshop ist das
Formatieren ab Werk ausgeschaltet. Zum Einschalten in den VS-Code-Einstellungen
`latex-workshop.formatting.latex` auf `latexindent` stellen, dann im Dokument
**Umschalt+Alt+F** drücken.

Erscheint `Can't locate YAML/Tiny.pm in @INC`, wird ein anderes Perl verwendet (siehe
„Es wird ein anderes Perl verwendet“) oder `PERL5LIB` ist gesetzt.

## Der Installer lehnt den gewählten Ordner ab

* „…enthält Zeichen, mit denen Perl … nicht umgehen kann“ → siehe oben, anderen
  Ordner wählen (z. B. `C:\Perl4LaTeX`).
* „…existiert bereits und enthält andere Dateien“ → Schutz vor dem
  Überschreiben fremder Dateien. Leeren oder neuen Ordner wählen.
* „…enthält eine Datei oder einen Ordner, der nicht zu Perl4LaTeX gehört“ → Die
  genannte Datei würde beim Aktualisieren gelöscht. Verschieben Sie sie an einen
  Ort außerhalb des Perl4LaTeX-Ordners und starten Sie das Setup erneut.
* „Perl4LaTeX ist bereits in einem anderen Ordner installiert“ → den genannten Ordner
  wählen oder Perl4LaTeX zuerst über **Einstellungen → Apps** deinstallieren.
* „…enthält eine Perl4LaTeX-Installation, die das Setup nicht aktualisieren kann“ →
  Perl4LaTeX zuerst über **Einstellungen → Apps** deinstallieren, übrig gebliebene
  Dateien aus dem Ordner verschieben, Setup erneut starten.

## Windows SmartScreen / Virenscanner

* SmartScreen warnt bei unsignierten, selten heruntergeladenen Programmen.
  „Weitere Informationen → Trotzdem ausführen“, nachdem Sie die Herkunft geprüft
  haben (siehe [INSTALLATION.md](INSTALLATION.md)).
* Meldet der Installer am Ende, dass der Selbsttest fehlgeschlagen ist, hat oft
  ein Virenscanner `perl.exe` blockiert (in dessen Quarantäne nachsehen), oder
  `PERL5LIB` bzw. `PERL5OPT` ist gesetzt (siehe „Can't locate …“ oben).
  **Beheben Sie die Ursache und führen Sie den Installer danach erneut aus.**
  Bei einer Erstinstallation steht Perl4LaTeX bis dahin nicht im PATH.

## Der PATH-Eintrag bleibt nach der Deinstallation stehen

Meldet die Deinstallation, dass sie den Eintrag nicht entfernen konnte, löschen Sie ihn von
Hand: **Systemsteuerung → System → Erweiterte Systemeinstellungen → Umgebungsvariablen**,
im oberen Bereich `Path` bearbeiten und den Ordner `…\Perl4LaTeX\perl\bin` entfernen. Er
schadet nicht, ist aber überflüssig.

## Latexmk läuft, aber Biber fehlt

Biber gehört zu MiKTeX (nicht zu Perl4LaTeX). In der MiKTeX Console unter „Pakete“
das Paket `biber` installieren bzw. „Fehlende Pakete automatisch installieren“
aktivieren.

## Protokolldateien

Der Installer schreibt ein Protokoll nach `%TEMP%\Setup Log JJJJ-MM-TT #NNN.txt`.
Es enthält u. a., welche anderen Perl-Installationen gefunden wurden und was am
PATH geändert wurde.
