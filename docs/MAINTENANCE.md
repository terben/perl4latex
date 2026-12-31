# Wartungsanleitung für den Projektbetreiber

Diese Anleitung ist für den Fall geschrieben, dass Sie sich an nichts mehr
erinnern. Sie erklärt, wie das Projekt funktioniert, wie Sie auf eine neue
Perl-Version aktualisieren und wie Sie einen Release veröffentlichen.

**Kurzfassung eines gewöhnlichen Updates:**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly    # neue Version?
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -Write        # eintragen
# config\project.json: version erhöhen, CHANGELOG.md und die Dateien aus Abschnitt 6.3 anpassen
powershell -ExecutionPolicy Bypass -File scripts\build-perl.ps1 -RunPerlTests      # Perls eigene Tests
powershell -ExecutionPolicy Bypass -File scripts\build.ps1
powershell -ExecutionPolicy Bypass -File scripts\test.ps1 -Release -PreviousInstaller <alter Installer> -OtherPerlDir <bin-Ordner eines anderen Perl>
# manuelle Abnahme nach Abschnitt 9.2
git commit … ; git push ; gh workflow run build.yml --ref main   # CI manuell starten, grün abwarten
git tag vX.Y.Z ; git push origin vX.Y.Z   # CI baut, testet, legt Release-Entwurf an
```

---

## Inhalt

1. [Überblick: Wie das Projekt funktioniert](#1-überblick-wie-das-projekt-funktioniert)
2. [Werkzeuge für einen lokalen Build](#2-werkzeuge-für-einen-lokalen-build)
3. [Versionen: zwei verschiedene Nummern](#3-versionen-zwei-verschiedene-nummern)
4. [Wann ist ein Update sinnvoll oder notwendig?](#4-wann-ist-ein-update-sinnvoll-oder-notwendig)
5. [Erkennen, dass eine neue Perl-Version verfügbar ist](#5-erkennen-dass-eine-neue-perl-version-verfügbar-ist)
6. [Update durchführen](#6-update-durchführen)
7. [Neuen Installer bauen](#7-neuen-installer-bauen)
8. [Kompatibilität mit MiKTeX und Latexmk prüfen](#8-kompatibilität-mit-miktex-und-latexmk-prüfen)
9. [Installations-, Upgrade- und Deinstallationstests](#9-installations--upgrade--und-deinstallationstests)
10. [Release veröffentlichen](#10-release-veröffentlichen)
11. [Zurück zu einer früheren Version](#11-zurück-zu-einer-früheren-version)
12. [Wenn der Perl-Build fehlschlägt](#12-wenn-der-perl-build-fehlschlägt)
13. [GitHub Actions](#13-github-actions)
14. [Digitale Signatur einrichten](#14-digitale-signatur-einrichten)
15. [Dateien im Repository](#15-dateien-im-repository)
16. [Release-Checkliste](#16-release-checkliste)

---

## 1. Überblick: Wie das Projekt funktioniert

```
Perl-Quellcode (CPAN) ─┐
                       ├─(1) build-perl.ps1──► work\perl-build\<Version>-<Kennung>\perl
Compiler (WinLibs) ────┘     SHA-256 geprüft                │
                             kompiliert, verkleinert        │
                                                (2) stage-perl.ps1
                                                            ▼
                             work\stage\perl, work\stage\licenses
                             Version, DLLs, Module geprüft
                                                            │
                                 (3) build.ps1 + Inno Setup (installer\perl4latex.iss)
                                                            ▼
                             dist\Perl4LaTeX-Setup-<ver>-perl<perl>-x64.exe
                             dist\…exe.sha256
                                                            │
                                               (4) test.ps1 ▼  echte Installation/Deinstallation
```

`build.ps1` ruft die Schritte 1 bis 3 selbst auf. Sie brauchen normalerweise nur
diesen einen Befehl.

* **Perl** wird aus dem unveränderten offiziellen Quellcode kompiliert. Der
  Compiler (GCC, Teil von MinGW-w64) ist eine ZIP-Datei, die nur nach `work\`
  entpackt wird. Auf Ihrem Rechner wird nichts installiert.
* Die Laufzeitbibliotheken des Compilers werden fest eingebunden („statisch
  gelinkt“). Das fertige Perl braucht deshalb nur DLLs, die zu Windows gehören.
* Welche Dateien verwendet werden, steht **nur** in `config\upstream.json`
  (URLs, Größe, SHA-256).
* Ein fertig gebautes Perl wird wiederverwendet, solange Quellcode, Compiler und
  Build-Skripte gleich bleiben. Die *Kennung* im Ordnernamen hängt davon ab.
* Der Installer (Inno Setup) installiert pro Benutzer nach
  `%LOCALAPPDATA%\Perl4LaTeX`, hängt `…\Perl4LaTeX\perl\bin` an den Benutzer-PATH an und
  merkt sich in `HKCU\Software\Perl4LaTeX\Installer` (Wert `PathEntry`), dass er den
  Eintrag selbst angelegt hat. Nur dann entfernt die Deinstallation ihn wieder.
* Beim Upgrade löscht der Installer zuerst `…\Perl4LaTeX\perl` und
  `…\Perl4LaTeX\licenses` vollständig und kopiert dann die neuen Dateien. So bleiben
  keine Reste alter Perl-Versionen zurück. Vorher vergleicht er den Zielordner mit
  dem registrierten Installationsort und prüft beide Teilbäume gegen die
  mitinstallierte Liste `installed-files.txt`. Zusätzliche Dateien und Ordner sowie
  Verknüpfungen in diesen Bäumen verhindern das Upgrade; die Meldung nennt den
  ersten Fund. Fehlt ein Teilbaum ganz (z. B. nach einem abgebrochenen Upgrade),
  wird er einfach neu installiert. Lokal geänderte Inhalte unter bekannten
  Paketdateinamen werden beim Upgrade ersetzt.
* **Neue Versionen eintragen** (`update-upstream.ps1`, nur für Sie) und
  **Release-Build** (`build.ps1`, auch in CI) sind getrennt: Der Build verwendet
  ausschließlich die festgelegten Werte und bricht bei jeder Abweichung ab.

## 2. Werkzeuge für einen lokalen Build

| Werkzeug | Wofür | Bezug |
|---|---|---|
| Windows 10/11 x64 | Build und Test | – |
| Windows PowerShell 5.1, `curl.exe`, `tar.exe` | Skripte, Downloads, Entpacken | in Windows enthalten |
| GCC/MinGW-w64 (WinLibs) | Perl kompilieren | lädt `build-perl.ps1` selbst (276 MB, entpackt über 1 GB) |
| Inno Setup (Version siehe `config\upstream.json` → `innoSetup`) | Installer kompilieren | `scripts\install-build-tools.ps1` installiert die festgelegte Version ohne Adminrechte und prüft SHA-256 + Signatur |
| MiKTeX | nur für LaTeX-Tests | <https://miktex.org/download> |
| Git | Versionsverwaltung | <https://git-scm.com> |

Einmalig:

```powershell
cd <Repository>
powershell -ExecutionPolicy Bypass -File scripts\install-build-tools.ps1
```

`-ExecutionPolicy Bypass` gilt nur für diesen einen Aufruf und ändert keine
Systemeinstellung.

**Ordner:** Das Repository muss in einem Ordner **ohne Leerzeichen, Umlaute und
Sonderzeichen** liegen, weil Perls Makefile das nicht verträgt. Das Skript prüft das.
Rechnen Sie mit einigen GB Platz in `work\`. Der Ordner kann jederzeit gelöscht werden.

`build.ps1` kompiliert nur mit genau der festgelegten Inno-Setup-Version. Ist
eine andere installiert (z. B. Inno Setup 6 auf GitHub-Runnern), bricht der
Build mit „Falsche Inno-Setup-Version“ ab. Abhilfe: `install-build-tools.ps1`
ausführen; es installiert nach `%LOCALAPPDATA%\Programs\Inno Setup <Hauptversion>`,
und dieser Ort wird bevorzugt. Wer bewusst eine neue Inno-Setup-Version
einsetzt, trägt sie in `config\upstream.json` → `innoSetup` ein (URL, SHA-256).

## 3. Versionen: zwei verschiedene Nummern

| Was | Wo | Beispiel | Wer ändert sie |
|---|---|---|---|
| **Installer-Projekt** (SemVer `MAJOR.MINOR.PATCH`) | `config\project.json` → `version` | `1.0.0` | Sie, bei jedem Release |
| **Perl** | `config\upstream.json` → `perl.version` | `5.44.0` | `update-upstream.ps1` |

Die Compiler-Version (`config\upstream.json` → `compiler`) steht nicht im Dateinamen,
aber in der installierten `README.txt` und in `Perl4LaTeX-Installer.json`.

Regeln für die Projektversion:
* **PATCH** (1.0.0 → 1.0.1): Fehlerbehebung am Installer, gleiche Perl-Version.
* **MINOR** (1.0.x → 1.1.0): neue Perl-Version oder neue Funktion.
* **MAJOR** (1.x → 2.0.0): Änderungen, bei denen Anwender etwas anders machen müssen.

Dateiname des Installers: `Perl4LaTeX-Setup-<Projekt>-perl<Perl>-x64.exe`.

**Die `appId` in `config\project.json` darf nie geändert werden.** Daran erkennt
Windows, dass eine neue Version ein Upgrade der alten ist (ein einziger Eintrag
in „Installierte Apps“).

## 4. Wann ist ein Update sinnvoll oder notwendig?

**Notwendig:**
* Eine neue Latexmk-Version (über MiKTeX-Updates) braucht ein Perl-Modul oder
  eine Perl-Version, die Perl4LaTeX nicht hat (Tests `I9`/`L1` schlagen fehl).
* Eine Sicherheitslücke in Perl, die bei der Nutzung relevant ist (Latexmk
  verarbeitet nur lokale Dateien des Anwenders, das Risiko ist meist gering).
  Informationsquellen: <https://www.cve.org> (Suche „perl“) und `perldelta` neuer
  Perl-Versionen unter <https://perldoc.perl.org/>.
* Ein Fehler im Installer.

**Sinnvoll:** etwa einmal pro Jahr. Perl veröffentlicht meist im Frühsommer eine
neue stabile Reihe (5.42, 5.44, …). Warten Sie ruhig die erste Fehlerkorrektur
(5.46.1 statt 5.46.0) ab.

**Nicht nötig:** jede kleine Perl-Version und jede neue Compiler-Version. Solange
Latexmk funktioniert, kann eine Version jahrelang unverändert bleiben.

**Compiler wechseln** nur mit Grund: eine neue Perl-Version lässt sich mit dem
alten nicht bauen, ein Fehler im Compiler ist behoben, oder das festgelegte Paket
ist nicht mehr herunterladbar.

## 5. Erkennen, dass eine neue Perl-Version verfügbar ist

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly
```

Das Skript liest die Versionsliste auf `www.cpan.org` und die WinLibs-Releases auf
GitHub und vergleicht beides mit `config\upstream.json`. Die Konfiguration bleibt unverändert.
Ausgabe: „Perl ist aktuell“ oder „NEUE PERL-VERSION VERFUEGBAR“.

Stabile Perl-Versionen haben eine **gerade** zweite Zahl (5.42, 5.44). Ungerade
(5.43, 5.45) sind Entwicklerversionen und werden ignoriert.

## 6. Update durchführen

### 6.1 Neue Version eintragen

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1           # nur anzeigen
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -Write    # eintragen
```

Weitere Schalter: `-PerlVersion 5.44.1` für eine bestimmte Version, `-Compiler`,
um auch den Compiler auf das neueste WinLibs-Paket umzustellen.

### 6.2 Woher kommen Prüfsumme und Vertrauen?

* **Perl:** Das Skript holt die SHA-256 von `www.cpan.org` und unabhängig davon von
  metaCPAN, lädt den Quellcode und vergleicht alle drei Werte. Das ist **keine**
  kryptografische Signaturprüfung, sondern ein Abgleich zweier Quellen.
* **Compiler:** Verglichen werden die von GitHub berechnete Prüfsumme, die
  `.sha256`-Datei des Anbieters und der eigene Download.

Weichen die Werte ab, bricht das Skript ab. Dann **nichts** von Hand eintragen,
sondern einige Tage später erneut versuchen und die Ursache klären.

### 6.3 Was ist von Hand anzupassen?

* `config\project.json` → `version` erhöhen.
* `CHANGELOG.md` → neuen Abschnitt schreiben.
* `licenses\THIRD-PARTY-NOTICES.md` → Perl-Version, URL und SHA-256, ggf. Compiler. Der
  Build bricht ab, wenn die Angaben nicht zu `config\upstream.json` passen.
* `licenses\bundled\Unicode-mappings-NOTICE.txt` → mit den Kommentaren am Anfang der Dateien
  `cpan/Encode/ucm/*.ucm` im neuen Quellarchiv vergleichen (ändern sich praktisch nie).
* `docs\INSTALLATION.md` → Dateiname im Prüfsummen-Beispiel und erwartete Perl-Version.
* `licenses\perl\` → `Artistic` und `Copying` mit dem neuen Quellarchiv vergleichen
  (ändern sich praktisch nie), ebenso den Lizenzabschnitt in dessen `README`.
* Zusatzmodule für latexindent (`config\upstream.json` → `modules`): `-CheckOnly` zeigt
  neue Versionen an. Eine Aktualisierung ist nur nötig, wenn latexindent sie verlangt.
  Version, Dateiname, URLs, Größe und SHA-256 von Hand eintragen; die Prüfsumme nennt
  `https://fastapi.metacpan.org/v1/download_url/<Modul>` (`checksum_sha256`). Nur Module aus
  reinem Perl sind möglich. Lizenztext in `licenses\modules\` und Versionen in
  `THIRD-PARTY-NOTICES.md` und `CHANGELOG.md` anpassen.
* Neue Compiler-Version? → Texte in `licenses\compiler\` mit dem Compiler-Paket
  vergleichen.
* Neue Latexmk-Module? → `config\required-perl-modules.txt` (siehe Abschnitt 8).
* `docs\LICENSING.md` und `docs\RESEARCH.md`: genannte Versionen anpassen.
* Upgrade-Test: `tests\upgrade-baseline\upstream-*.json` kann auf die
  **bisherige** Version zeigen (alte `config\upstream.json` dorthin kopieren,
  `_comment` anpassen).

### 6.4 Perls eigene Testsuite

Bei jeder neuen Perl- oder Compiler-Version einmal ausführen:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build-perl.ps1 -RunPerlTests
```

Das baut Perl neu und startet rund 2900 Testdateien. Am 31.12.2026 dauerte das
etwa eine halbe Stunde. Währenddessen den Rechner möglichst nicht stark belasten,
weil einige Tests Zeiten messen. Das Protokoll liegt als `test.log` in
`work\perl-build\<Version>-<Kennung>\`. `build.ps1` verwendet danach genau dieses
geprüfte Perl.

Schlagen einzelne Tests fehl: Test zuerst wiederholen. Danach im Protokoll nachsehen,
ob er Netzwerk, Uhrzeit oder Dateirechte betrifft (oft eine Eigenheit des
Rechners), und unter <https://github.com/Perl/perl5/issues> nach dem Testnamen suchen.
Das Ergebnis im Testbericht festhalten.

## 7. Neuen Installer bauen

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build.ps1
```

Ergebnis: `dist\Perl4LaTeX-Setup-….exe` und `dist\Perl4LaTeX-Setup-….exe.sha256`.
Der erste Lauf lädt rund 300 MB und kompiliert Perl; weitere Läufe verwenden das
fertige Perl wieder. Downloads werden in `work\downloads` zwischengespeichert
(Prüfsumme wird bei jeder Verwendung erneut geprüft). `work\` und `dist\` sind von
Git ausgenommen.

Nützliche Optionen:
* `-SkipStage` – vorhandenes `work\stage` wiederverwenden (nur beim Arbeiten am
  `.iss`, **nicht** für Releases).
* `-VersionOverride 0.9.0` – andere Installer-Version (nur Tests).
* `-UpstreamConfig <Datei>` – andere Upstream-Konfiguration (nur Tests).
* `-StageDir <Ordner>` – neuer, leerer oder bereits vom Build markierter
  Arbeitsordner. Die Markierung bindet ihn an seinen absoluten Pfad.
  Beim Test eines solchen Builds denselben Ordner an `test.ps1 -StageDir` übergeben.
* `-SignToolCommand '…' -ExpectedSigner '…'` – signieren (Abschnitt 14).
* `build-perl.ps1 -Force` – Perl neu kompilieren, auch wenn ein Paket vorhanden ist. Auch
  der Compiler wird dabei aus dem geprüften Archiv frisch entpackt. Vor einem Release und
  bei rätselhaften Compilerfehlern verwenden.

Schlägt ein Build fehl, bleiben ein vorhandener Installer gleichen Namens und seine
`.sha256`-Datei unverändert.

Meldung „Belegter Ordner ohne passende Staging-Markierung“: Das Repository wurde
verschoben, oder in `work\stage` liegt etwas Fremdes. Inhalt ansehen, dann den
Ordner löschen; er wird bei jedem Build neu erzeugt.

Der Installer liefert Exitcode 10, wenn nach dem Kopieren der Perl-Selbsttest
oder das Schreiben des Benutzer-PATH fehlschlägt. Die Dateien bleiben installiert
und können regulär deinstalliert werden. Bei fehlgeschlagenem Selbsttest fügt
das Setup keinen PATH-Eintrag hinzu. Kann die Deinstallation den PATH-Eintrag nicht
entfernen, meldet sie das und behält den Vermerk `PathEntry` in der Registry. Eine
erneute Installation und Deinstallation räumt den Eintrag dann auf (Test `D10`).

Hinweis zur Reproduzierbarkeit: Die **Eingaben** sind vollständig festgelegt
(SHA-256 von Quellcode, Compiler und Inno Setup). Die Ergebnisse sind nicht
bitgenau reproduzierbar, weil Perl und Inno Setup Zeitstempel einbetten. Dass der
Installer genau das geprüfte Perl enthält, prüft Test `I5`.

## 8. Kompatibilität mit MiKTeX und Latexmk prüfen

1. MiKTeX aktualisieren (MiKTeX Console → Updates).
2. Prüfen, ob Latexmk neue Module verwendet:
   ```powershell
   $pl = "$env:LOCALAPPDATA\Programs\MiKTeX\scripts\latexmk\latexmk.pl"
   Select-String -Path $pl -Pattern '^\s*(use|require)\s+[A-Z]' | ForEach-Object Line | Sort-Object -Unique
   Select-String -Path $pl -Pattern 'require Win32|eval\s*\{\s*require'
   ```
   Neue Module in `config\required-perl-modules.txt` aufnehmen. Bei einer
   systemweiten MiKTeX-Installation liegt `latexmk.pl` unter
   `C:\Program Files\MiKTeX\scripts\latexmk\`.
3. `scripts\test.ps1` ausführen (Tests `I9`, `L1`–`L8`).

## 9. Installations-, Upgrade- und Deinstallationstests

### 9.1 Automatisierte Tests

Vor jedem Release als **Freigabelauf**, danach ein Lauf im Standardordner:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test.ps1 -Release -PreviousInstaller <alter-Installer.exe> -OtherPerlDir "C:\Program Files\Git\usr\bin"
powershell -ExecutionPolicy Bypass -File scripts\test.ps1 -Suite Install -DefaultInstallDir -RequireLatex
```

`-Release` besteht nur, wenn vorher kein Perl im PATH steht, MiKTeX vorhanden ist und jeder
Pflichttest gelaufen und bestanden ist (`$requiredIds` in `test.ps1`). Übersprungene Tests
gelten als Fehler. Als anderes Perl eignet sich jedes, das **nicht** im PATH steht, zum
Beispiel das von Git für Windows; die CI verwendet Strawberry Perl. Im zweiten Lauf ist
`U3` (Upgrade) übersprungen, das ist in Ordnung. Während der Entwicklung genügt der
Aufruf ohne `-Release`. Nie zwei Läufe gleichzeitig starten.

* **Vorsicht:** Der Test installiert/deinstalliert wirklich (für Ihr
  Benutzerkonto) und verändert vorübergehend Ihren Benutzer-PATH. Der
  ursprüngliche Wert wird in `work\tests\path-backup.txt` gesichert und am Ende
  exakt wiederhergestellt. Ist Perl4LaTeX bei Ihnen bereits installiert, bricht der
  Test ab (er fasst keine echte Installation an). Am bequemsten in der
  **Windows-Sandbox** oder einer VM testen.
* Einen „alten“ Installer für den Upgrade-Test erhalten Sie
  * vom letzten GitHub-Release, oder
  * per Build mit der Baseline-Konfiguration:
    ```powershell
    powershell -ExecutionPolicy Bypass -File scripts\build.ps1 -UpstreamConfig tests\upgrade-baseline\upstream-perl5.42.json -VersionOverride 0.9.0 -StageDir work\stage-baseline -OutputDir work\baseline-dist
    ```
* Weitere Schalter: `-DefaultInstallDir` (in `%LOCALAPPDATA%\Perl4LaTeX` statt in
  einen Testordner mit Umlauten), `-OtherPerlDir C:\Strawberry\perl\bin`
  (echtes Strawberry Perl statt Simulation), `-Suite Static,Stage` (ohne
  Installation), `-SkipLatex`.
* Ergebnis: Konsole + `work\test-results\test-report-*.md`.

### 9.2 Manuelle Abnahme vor jedem Release

Diese Punkte lassen sich nicht automatisieren. Umgebung: eine frische virtuelle Maschine
**ohne Perl**, angemeldet als **Standardbenutzer**, mit Snapshots. Benötigt werden der
Kandidat aus `dist\`, der ältere Installer (siehe oben) und die Dateien aus `tests\latex\`.

*Die Windows-Sandbox* (Windows Pro: „Windows-Features aktivieren oder deaktivieren“ →
„Windows-Sandbox“) startet jedes Mal sauber und ist schnell bereit. Ihr Benutzer ist aber
Administrator, und ihr fehlen Snapshots. Sie eignet sich für die Teile A bis D; der
Nachweis als Standardbenutzer braucht eine VM oder ein eigenes Windows-Benutzerkonto ohne
Adminrechte.

**Vorbereitung**
1. Notieren: Windows-Version (`winver`) und SHA-256 des Kandidaten (`Get-FileHash`).
2. In PowerShell: `Get-Command perl` findet nichts. Benutzer-PATH notieren:
   `[Environment]::GetEnvironmentVariable('Path','User')`
3. MiKTeX für den aktuellen Benutzer installieren, in der MiKTeX Console nach Updates
   suchen. VS Code und die Erweiterung LaTeX Workshop installieren. Versionen notieren.
   Snapshot anlegen.

**A. Erstinstallation per Doppelklick**
1. Kandidaten doppelt anklicken. Es erscheint keine Abfrage nach Administratorrechten.
2. Das Setup erscheint in der Sprache von Windows (Deutsch oder Englisch), ohne danach zu
   fragen. Alle Texte lesen, dann abbrechen. Die andere Sprache lässt sich in PowerShell mit
   `/LANG=en` bzw. `/LANG=de` hinter dem Dateinamen des Installers ansehen. Eine Auswahl
   erscheint nur, wenn Windows in einer dritten Sprache läuft.
3. Ungeeigneter Ordner: `C:\Test;Ordner` eingeben → verständliche Meldung, Setup bleibt auf
   der Seite. Ebenso ein vorhandener Ordner mit einer fremden Datei.
4. Standardordner übernehmen, installieren → Erfolgsmeldung mit Hinweis auf VS Code.
5. Neues PowerShell-Fenster: `perl -v` und `latexmk -v` geben Versionen aus.

**B. VS Code**
1. VS Code neu starten, Ordner mit `pdflatex-workshop.tex` öffnen, eine Zeile ändern und
   speichern → die PDF-Datei entsteht neu (Uhrzeit prüfen) und zeigt die Änderung.
2. Einstellung `latex-workshop.formatting.latex` auf `latexindent` stellen. In einem Dokument
   mit Umlaut eine Zeile innerhalb einer Umgebung falsch einrücken, Umschalt+Alt+F →
   Einrückung stimmt, Umlaute sind unverändert.

**C. Deinstallation**
1. Einstellungen → Apps → Installierte Apps → Perl4LaTeX → Deinstallieren.
2. `%LOCALAPPDATA%\Perl4LaTeX` ist weg, der Benutzer-PATH entspricht dem notierten Wert.

**D. Upgrade und anderes Perl** (Snapshot zurücksetzen oder nach C fortfahren)
1. Älteren Installer per Doppelklick installieren, `perl -v` zeigt die alte Version.
2. Kandidaten darüber installieren: `perl -v` zeigt die neue Version, unter „Installierte
   Apps“ steht genau ein Eintrag. In VS Code entsteht wieder eine PDF-Datei.
3. Deinstallieren. Ein anderes Perl (z. B. Strawberry Perl) installieren, dann den Kandidaten:
   Hinweis auf das vorhandene Perl erscheint, dieses bleibt vorrangig
   (`Get-Command perl -All`).

**Ergebnis** mit Datum, den notierten Versionen und dem Installer-Hash in
`docs\TESTREPORT.md` eintragen.

## 10. Release veröffentlichen

1. Checkliste (Abschnitt 16) abarbeiten.
2. Commit, dann Tag **mit exakt der Version aus `config\project.json`**:
   ```powershell
   git tag v1.1.0
   git push origin main
   git push origin v1.1.0      # nur diesen Tag, nicht --tags
   ```
3. GitHub Actions baut und testet. Bei Erfolg wird ein **Release-Entwurf**
   (Draft) mit Installer, `.sha256` und dem Perl-Quellarchiv `perl-….tar.gz` angelegt.
   Das Quellarchiv liegt aus Lizenzgründen bei (`LICENSING.md`); nicht entfernen.
4. Auf GitHub → Releases → Entwurf öffnen, Text aus `CHANGELOG.md` einfügen,
   Assets herunterladen und kontrollieren:
   * Genau drei Dateien: Installer, `.sha256`, Perl-Quellarchiv.
   * `Get-FileHash` des Installers = Wert in der `.sha256`-Datei.
   * `Get-FileHash` des Quellarchivs = `perl.sha256` in `config\upstream.json`.
   * Der Tag zeigt auf den geprüften Commit, und
     `https://github.com/terben/perl4latex/tree/vX.Y.Z` ist ohne Anmeldung abrufbar (darauf
     verweist die installierte `README.txt`).
   * Im CI-Testbericht: `R2` bestanden, `L2` nennt Perl4LaTeX, `P1` nennt Strawberry Perl,
     `U3` ist gelaufen. Ein Vergleich mit dem Hash des lokalen Builds ist nicht möglich
     (siehe Reproduzierbarkeit).

   Dann **Publish**.
5. Prüfen, ob `…/releases/latest` auf das neue Release zeigt. README und
   `docs\INSTALLATION.md` verlinken dorthin und müssen nicht angepasst werden.

## 11. Zurück zu einer früheren Version

* **Für Anwender:** Ältere Installer bleiben auf der GitHub-Release-Seite.
  Ein älterer Installer kann über eine neuere Version installiert werden
  (gleiche `appId`; Perl-Ordner wird komplett ersetzt).
* **Im Repository:** Die letzte funktionierende Konfiguration steckt in Git:
  ```powershell
  git log --oneline -- config/upstream.json
  git checkout <commit> -- config/upstream.json
  ```
  Dann Projektversion **erhöhen** (nie eine Versionsnummer wiederverwenden),
  bauen, testen, veröffentlichen.
* Ein fehlerhaftes Release auf GitHub als „Pre-release“ markieren oder löschen
  und im CHANGELOG vermerken.

## 12. Wenn der Perl-Build fehlschlägt

Alle Prüfungen brechen mit einer klaren Meldung ab. Protokolle (`compile.log`,
`test.log`, `install.log`) liegen in `work\perl-build\<Version>-<Kennung>\`.

| Meldung | Ursache | Abhilfe |
|---|---|---|
| Download schlägt fehl oder Prüfsumme falsch | Datei verschoben, ersetzt oder beschädigt | URL im Browser prüfen; bei Perl steht eine zweite Quelle in `perl.urls`. Fehlt das WinLibs-Paket dauerhaft: `update-upstream.ps1 -Compiler` |
| `Perl laesst sich nur in einem Ordner ohne Leerzeichen … bauen` | Repository liegt in einem ungeeigneten Ordner | Repository verschieben, z. B. nach `D:\git\…` |
| `Schritt 'compile' fehlgeschlagen` | neue Perl- und alte Compiler-Version passen nicht zusammen, oder der Virenscanner blockiert | Ende des Protokolls lesen; `README.win32` im Quellarchiv nennt die unterstützten GCC-Versionen; ggf. Compiler aktualisieren |
| `win32\GNUmakefile fehlt im Quellcode` | Perl hat den Windows-Build umgebaut | `README.win32` des neuen Quellarchivs lesen, `build-perl.ps1` anpassen |
| `Unerwarteter Aufbau: Config…` | Perl schreibt seine Konfigurationsdateien anders | `scripts\lib\relocate-config.pl` anpassen |
| `Es werden DLLs benoetigt, die nicht zu Windows gehoeren` | statisches Linken hat nicht gegriffen, oder Perl nutzt eine weitere Windows-DLL | genannte DLL prüfen. Stammt sie vom Compiler: `LINK_DBG` in `build-perl.ps1` gegen das neue Makefile prüfen. Gehört sie sicher zu Windows 10: in `scripts\lib\check-imports.pl` ergänzen |
| `Spur des Build-Rechners` | Perl speichert einen weiteren Pfad oder Namen | `relocate-config.pl` bzw. `$buildEnv` in `build-perl.ps1` ergänzen |
| `Modulpruefung fehlgeschlagen` | Modul gehört nicht mehr zu Perl | prüfen, ob Latexmk es wirklich braucht; sonst bei der bisherigen Perl-Version bleiben |

Im Notfall bleibt die bisherige Version einfach bestehen: Ein funktionierendes Perl
muss nicht aktualisiert werden.

## 13. GitHub Actions

Datei: `.github/workflows/build.yml`.

### 13.1 Wann läuft der Workflow?

Nur in zwei Fällen:

* **Automatisch beim Push eines Tags `v…`** (z. B. `v1.1.0`). Dann wird
  zusätzlich ein Release-Entwurf angelegt (Abschnitt 10).
* **Manuell**, wenn Sie ihn starten (siehe 13.2).

Gewöhnliche Pushes auf `main` und Pull-Requests starten **keinen** Lauf. Das
spart Actions-Minuten, solange das Repository privat ist. Fehler fallen dafür
erst auf, wenn Sie den Lauf starten. Starten Sie ihn deshalb **vor jedem
Release-Tag** und nach größeren Änderungen an Skripten, Installer oder
Konfiguration.

### 13.2 Workflow manuell starten

Der Lauf verwendet den Stand, der auf GitHub liegt. Änderungen also zuerst
pushen (`git push`).

**Im Browser:**

1. Repository auf GitHub öffnen → Reiter **Actions**.
2. Links den Workflow **„Build und Test“** auswählen.
3. Rechts auf **„Run workflow“** klicken, Branch `main` lassen, erneut
   **„Run workflow“** klicken.
4. Nach wenigen Sekunden erscheint der Lauf in der Liste. Ein Klick darauf
   zeigt die einzelnen Schritte. Der Lauf bricht spätestens nach 120 Minuten
   ab (`timeout-minutes` in `build.yml`).
5. Ergebnis: grüner Haken = alles bestanden. Unten auf der Seite des Laufs
   unter **Artifacts** liegen `perl4latex-installer` (Installer, `.sha256`, Perl-Quellarchiv) und
   `test-report` (Testbericht).

**Auf der Kommandozeile** (GitHub CLI `gh`, im Projektordner):

```powershell
gh workflow run build.yml --ref main     # Lauf starten
gh run list --workflow build.yml         # Läufe anzeigen (neuester oben)
gh run watch                             # laufenden Lauf verfolgen (Auswahl)
gh run view <Lauf-ID> --log-failed       # bei Fehler: Log der fehlgeschlagenen Schritte
gh run download <Lauf-ID>                # Artefakte herunterladen
```

### 13.3 Öffentliches oder privates Repository

* **Privat:** Es gilt ein monatliches Freikontingent an Actions-Minuten.
  Windows-Minuten werden stärker angerechnet als Linux-Minuten. Deshalb die
  sparsamen Auslöser aus 13.1.
* **Öffentlich:** Die Standard-Runner (auch Windows) sind kostenlos und ohne
  Minutenbegrenzung. Dann können Sie die automatischen Läufe wieder
  einschalten, indem Sie in `build.yml` unter `on:` ergänzen:
  ```yaml
  on:
    push:
      branches: [main]
      tags: ['v*']
    pull_request:
    workflow_dispatch:
  ```
  Hinweise für öffentliche Repositories: Logs und Artefakte sind für alle
  sichtbar (das Projekt enthält keine Geheimnisse). Pull-Requests aus fremden
  Forks laufen erst nach Ihrer Freigabe (GitHub-Standard für neue Mitwirkende)
  und erhalten keine Secrets. Ein späteres Signaturzertifikat ist damit vor
  fremdem Code geschützt.

### 13.4 Ablauf eines Laufs

Ablauf auf `windows-2025`:

1. Bei Tags: prüft, ob Tag = `config\project.json`-Version.
2. Cache für `work\downloads` und das gebaute Perl. Bei Versions-Tags wird Perl
   immer frisch gebaut.
3. `install-build-tools.ps1` (Inno Setup, Hash + Signatur geprüft).
4. `build.ps1` (kompiliert Perl, baut den Installer) und Baseline-Build mit einem
   älteren Perl für den Upgrade-Test.
5. Entfernt alle Ordner mit `perl.exe` aus dem System- und dem Benutzer-PATH des Runners
   (die Runner-Images enthalten Strawberry Perl) – nur so ist „kein Perl
   vorhanden“ prüfbar. Strawberry wird danach im Test `P1` als „anderes Perl“
   verwendet. Fehlt es im Image, bricht der Lauf ab; dann muss dieser Schritt ein
   Strawberry Perl bereitstellen.
6. `tests\ci\install-miktex.ps1` – MiKTeX in der in `tests\ci\miktex.json`
   festgelegten Version, nur Testumgebung. Das MiKTeX-Setup ist **nicht**
   Authenticode-signiert; geprüft wird die auf <https://miktex.org/download>
   veröffentlichte SHA-256. Neue MiKTeX-Version testen: Dateiname, Größe und
   SHA-256 von dieser Seite in `miktex.json` übernehmen. Anschließend
   aktualisiert das Skript MiKTeX auf den aktuellen Paketstand (inkl. Latexmk).
7. `test.ps1 -Release` mit Upgrade- und Strawberry-Test. Jeder Pflichttest muss gelaufen
   und bestanden sein.
8. Artefakte: `perl4latex-installer` (exe + sha256 + Perl-Quellarchiv), `test-report`.
9. Bei Tags: Job `release` legt einen **Entwurf** an.

Einschränkung: Der Runner-Benutzer ist Administrator; der Test „ohne
Adminrechte“ ist dort nur eingeschränkt aussagekräftig (der Installer fordert
nie Adminrechte an und schreibt nur nach HKCU – das wird geprüft). Lokal ohne
Adminrechte testen.

Die Aktionen (`actions/checkout@v7` usw.) sind per Versions-Tag eingebunden. Für
maximale Lieferkettensicherheit können sie auf Commit-SHAs festgelegt werden.

## 14. Digitale Signatur einrichten

**Unterschied:** Ein unsignierter Installer löst bei vielen Anwendern eine
SmartScreen-Warnung aus („Der Computer wurde durch Windows geschützt“); man muss
„Weitere Informationen → Trotzdem ausführen“ wählen. Ein signierter Installer
zeigt den Herausgeber an; die Warnung verschwindet, sobald das Zertifikat bzw.
die Datei genug „Reputation“ gesammelt hat. Sicherheitsmechanismen werden in
keinem Fall umgangen oder abgeschaltet.

Optionen (Stand 2026, Preise ändern sich):
* **SignPath Foundation** – kostenlose Code-Signatur für Open-Source-Projekte
  (Antrag nötig, Integration in GitHub Actions).
* **Azure Trusted Signing / Artifact Signing** (Microsoft) – günstiges
  Abonnement, Identitätsprüfung nötig.
* Klassisches **OV/EV-Code-Signing-Zertifikat** einer CA (Schlüssel auf
  Hardware-Token, daher schwer in CI nutzbar).

Technische Integration (lokal, z. B. mit `signtool` aus dem Windows SDK):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build.ps1 `
  -SignToolCommand 'signtool.exe sign /fd sha256 /tr http://timestamp.digicert.com /td sha256 /a $f' `
  -ExpectedSigner 'Thomas Erben'
```

`-ExpectedSigner` ist der Name im Zertifikat. Ist die Signatur danach ungültig oder von
jemand anderem, bricht der Build ab.

`$f` wird von Inno Setup durch die zu signierende Datei ersetzt. Signiert werden
Installer **und** Deinstaller (`SignedUninstaller=yes`). In CI: das
Signaturverfahren des Anbieters als Schritt einfügen und `-SignToolCommand` samt
`-ExpectedSigner` übergeben; Zugangsdaten nur als GitHub-Secrets, **nie** im Repository
(`.gitignore` schließt `*.pfx`, `*.p12` aus).

## 15. Dateien im Repository

| Pfad | Zweck |
|---|---|
| `config\upstream.json` | **zentrale** Upstream-Konfiguration (Perl, Zusatzmodule, Compiler, Inno Setup) |
| `config\project.json` | Projektversion, `appId`, Herausgeber |
| `config\required-perl-modules.txt` | Module, die das Perl enthalten muss |
| `installer\perl4latex.iss` | Inno-Setup-Skript (Oberfläche, PATH-Logik, Prüfungen) |
| `installer\README-installed.txt` | Vorlage für die mitinstallierte README |
| `scripts\install-build-tools.ps1` | Inno Setup installieren |
| `scripts\build-perl.ps1` | Perl aus dem Quellcode bauen |
| `scripts\stage-perl.ps1` | gebautes Perl prüfen, Lizenzen dazulegen |
| `scripts\build.ps1` | Gesamtbuild |
| `scripts\test.ps1` | automatisierte Tests |
| `scripts\update-upstream.ps1` | neue Versionen ermitteln, prüfen, eintragen |
| `scripts\lib\common.ps1` | gemeinsame Funktionen |
| `scripts\lib\relocate-config.pl` | macht das gebaute Perl verschiebbar |
| `scripts\lib\check-imports.pl` | prüft, dass nur Windows-eigene DLLs benötigt werden |
| `tests\latex\` | Testdokumente |
| `tests\upgrade-baseline\` | ältere Upstream-Konfiguration für Upgrade-Tests |
| `tests\ci\install-miktex.ps1`, `tests\ci\miktex.json` | MiKTeX für CI (festgelegte Version + SHA-256) |
| `licenses\` | Lizenztexte, Drittanbieterhinweise |
| `docs\` | Dokumentation |
| `work\`, `dist\` | erzeugt, nicht in Git |

Kodierung: `.ps1`- und `.iss`-Dateien müssen **UTF-8 mit BOM** sein (sonst
verstümmelt Windows PowerShell 5.1 bzw. Inno Setup Umlaute). `.editorconfig`
stellt das in VS Code ein; Test `S3` prüft es.

## 16. Release-Checkliste

- [ ] `update-upstream.ps1 -CheckOnly` ausgeführt; ggf. Update nach Abschnitt 6
- [ ] Neue Perl- oder Compiler-Version: `build-perl.ps1 -RunPerlTests` bestanden
- [ ] `config\project.json` → `version` erhöht (SemVer), `appId` **unverändert**
- [ ] `licenses\THIRD-PARTY-NOTICES.md` an Perl- und Compiler-Version angepasst
- [ ] `config\required-perl-modules.txt` mit aktuellem `latexmk.pl` abgeglichen
- [ ] `docs\INSTALLATION.md`: Dateiname im Beispiel und erwartete Perl-Version stimmen
- [ ] `CHANGELOG.md` ergänzt
- [ ] `scripts\build-perl.ps1 -Force`, danach `scripts\build.ps1` erfolgreich
- [ ] Freigabelauf `scripts\test.ps1 -Release …` (Abschnitt 9.1): `R2` bestanden, 0 fehlgeschlagen, 0 übersprungen
- [ ] Lauf im Standardordner: 0 fehlgeschlagen, nur `U3` übersprungen
- [ ] Manuelle Abnahme in sauberer Umgebung (Abschnitt 9.2, Teile A bis D)
- [ ] `docs\TESTREPORT.md` aktualisiert
- [ ] Commit gepusht, CI manuell gestartet (Abschnitt 13.2) und grün
- [ ] Nur beim ersten Release: Hinweis „noch nicht veröffentlicht“ im README entfernt
- [ ] Tag `vX.Y.Z` einzeln gepusht (nicht `--tags`), CI grün
- [ ] Release-Entwurf geprüft (Abschnitt 10, Punkt 4: Dateien, Prüfsummen, Tag, Text) und veröffentlicht
- [ ] `…/releases/latest` zeigt auf das neue Release
