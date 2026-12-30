# Wartungsanleitung für den Projektbetreiber

Diese Anleitung ist für den Fall geschrieben, dass Sie sich an nichts mehr
erinnern. Sie erklärt, wie das Projekt funktioniert, wie Sie ein Update auf eine
neue TLPerl-Version durchführen und wie Sie einen Release veröffentlichen.

**Kurzfassung eines gewöhnlichen Updates:**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly    # neue Version?
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -Url <URL> -MirrorUrls <URL2> -Write
# config\project.json: version erhöhen, CHANGELOG.md ergänzen
powershell -ExecutionPolicy Bypass -File scripts\build.ps1
powershell -ExecutionPolicy Bypass -File scripts\test.ps1 -PreviousInstaller <alter Installer>
git commit … ; git push ; gh workflow run build.yml --ref main   # CI manuell starten, grün abwarten
git tag vX.Y.Z ; git push --tags   # CI baut, testet, legt Release-Entwurf an
```

---

## Inhalt

1. [Überblick: Wie das Projekt funktioniert](#1-überblick-wie-das-projekt-funktioniert)
2. [Werkzeuge für einen lokalen Build](#2-werkzeuge-für-einen-lokalen-build)
3. [Versionen: drei verschiedene Nummern](#3-versionen-drei-verschiedene-nummern)
4. [Wann ist ein Update sinnvoll oder notwendig?](#4-wann-ist-ein-update-sinnvoll-oder-notwendig)
5. [Erkennen, dass eine neue TLPerl-Version verfügbar ist](#5-erkennen-dass-eine-neue-tlperl-version-verfügbar-ist)
6. [Update durchführen (Upstream-Archiv, Prüfsumme, Konfiguration)](#6-update-durchführen)
7. [Neuen Installer bauen](#7-neuen-installer-bauen)
8. [Kompatibilität mit MiKTeX und Latexmk prüfen](#8-kompatibilität-mit-miktex-und-latexmk-prüfen)
9. [Installations-, Upgrade- und Deinstallationstests](#9-installations--upgrade--und-deinstallationstests)
10. [Release veröffentlichen](#10-release-veröffentlichen)
11. [Zurück zu einer früheren Version](#11-zurück-zu-einer-früheren-version)
12. [Wenn TeX Live die Struktur ändert](#12-wenn-tex-live-die-struktur-ändert)
13. [GitHub Actions](#13-github-actions)
14. [Digitale Signatur einrichten](#14-digitale-signatur-einrichten)
15. [Dateien im Repository](#15-dateien-im-repository)
16. [Release-Checkliste](#16-release-checkliste)

---

## 1. Überblick: Wie das Projekt funktioniert

```
TeX Live (TUG-Archiv)                       Dieses Repository
──────────────────────                       ─────────────────
install-tl.zip  ──(1) fetch-tlperl.ps1──►  work\stage\perl\      (nur tlpkg/tlperl)
                     SHA-256 geprüft         work\stage\licenses\
                     Version geprüft
                     Module geprüft
                                    (2) build.ps1 + Inno Setup (installer\tlperl.iss)
                                                    │
                                                    ▼
                               dist\TLPerl-Setup-<ver>-perl<perl>-tl<jahr>-x64.exe
                               dist\…exe.sha256
                                                    │
                                     (3) test.ps1   ▼  echte Installation/Deinstallation
```

* **TLPerl** ist der Ordner `tlpkg/tlperl` aus dem offiziellen
  TeX-Live-Netzwerkinstaller `install-tl.zip`. Er wird unverändert übernommen.
* Welche Datei verwendet wird, steht **nur** in `config\upstream.json`
  (URLs, Größe, SHA-256, erwartete Perl-Version, erwartete Dateianzahl).
* Der Installer (Inno Setup) installiert pro Benutzer nach
  `%LOCALAPPDATA%\TLPerl`, hängt `…\TLPerl\perl\bin` an den Benutzer-PATH an und
  merkt sich in `HKCU\Software\TLPerl\Installer` (Wert `PathEntry`), dass er den
  Eintrag selbst angelegt hat. Nur dann entfernt die Deinstallation ihn wieder.
* Beim Upgrade löscht der Installer zuerst `…\TLPerl\perl` und `…\TLPerl\licenses`
  vollständig und kopiert dann die neuen Dateien → keine Reste alter Perl-Versionen.
  Vorher vergleicht er den Zielordner mit dem registrierten Installationsort
  und prüft beide Teilbäume gegen die mitinstallierte Liste `installed-files.txt`.
  Zusätzliche Dateien und Ordner sowie Verknüpfungen in diesen Bäumen verhindern
  das Upgrade; die Meldung nennt den ersten Fund. Fehlt ein Teilbaum ganz (z. B.
  nach einem abgebrochenen Upgrade), wird er einfach neu installiert. Bei Entwicklungsinstallationen
  ohne Dateiliste die alte Version über die Windows-Einstellungen deinstallieren.
  Lokal geänderte Inhalte unter bekannten Paketdateinamen werden beim Upgrade ersetzt.
* **Beschaffung** (`update-upstream.ps1`, nur für Sie) und **Release-Build**
  (`build.ps1`, auch in CI) sind getrennt: Der Build verwendet ausschließlich die
  festgelegten Werte und bricht bei jeder Abweichung ab.

## 2. Werkzeuge für einen lokalen Build

| Werkzeug | Wofür | Bezug |
|---|---|---|
| Windows 10/11 x64 | Build und Test | – |
| Windows PowerShell 5.1 | alle Skripte (ist in Windows enthalten) | – |
| `curl.exe` | Downloads (seit Windows 10 1803 enthalten) | – |
| Inno Setup (Version siehe `config\upstream.json` → `innoSetup`) | Installer kompilieren | `scripts\install-build-tools.ps1` installiert die festgelegte Version ohne Adminrechte und prüft SHA-256 + Signatur |
| `gpgv.exe` | nur für `update-upstream.ps1` (Signaturprüfung) | in **Git für Windows** enthalten (`C:\Program Files\Git\usr\bin\gpgv.exe`) |
| MiKTeX | nur für LaTeX-Tests | <https://miktex.org/download> |
| Git | Versionsverwaltung | <https://git-scm.com> |

Einmalig:

```powershell
cd <Repository>
powershell -ExecutionPolicy Bypass -File scripts\install-build-tools.ps1
```

`-ExecutionPolicy Bypass` gilt nur für diesen einen Aufruf und ändert keine
Systemeinstellung.

`build.ps1` kompiliert nur mit genau der festgelegten Inno-Setup-Version. Ist
eine andere installiert (z. B. Inno Setup 6 auf GitHub-Runnern), bricht der
Build mit „Falsche Inno-Setup-Version“ ab. Abhilfe: `install-build-tools.ps1`
ausführen; es installiert nach `%LOCALAPPDATA%\Programs\Inno Setup <Hauptversion>`,
und dieser Ort wird bevorzugt. Wer bewusst eine neue Inno-Setup-Version
einsetzt, trägt sie in `config\upstream.json` → `innoSetup` ein (URL, SHA-256).

## 3. Versionen: drei verschiedene Nummern

| Was | Wo | Beispiel | Wer ändert sie |
|---|---|---|---|
| **Installer-Projekt** (SemVer `MAJOR.MINOR.PATCH`) | `config\project.json` → `version` | `1.0.0` | Sie, bei jedem Release |
| **Perl** | ergibt sich aus dem Upstream-Archiv; `config\upstream.json` → `texlive.expectedPerlVersion` | `5.42.0` | `update-upstream.ps1` |
| **TeX Live / Upstream-Archiv** | `config\upstream.json` → `texlive.release`, `snapshot`, `sha256` | `2026`, `20260301` | `update-upstream.ps1` |

Regeln für die Projektversion:
* **PATCH** (1.0.0 → 1.0.1): Fehlerbehebung am Installer, gleiche Perl-Version.
* **MINOR** (1.0.x → 1.1.0): neue TLPerl-/Perl-Version oder neue Funktion.
* **MAJOR** (1.x → 2.0.0): Änderungen, bei denen Anwender etwas anders machen müssen.

Dateiname des Installers: `TLPerl-Setup-<Projekt>-perl<Perl>-tl<TeX Live>-x64.exe`.

**Die `appId` in `config\project.json` darf nie geändert werden.** Daran erkennt
Windows, dass eine neue Version ein Upgrade der alten ist (ein einziger Eintrag
in „Installierte Apps“).

## 4. Wann ist ein Update sinnvoll oder notwendig?

**Notwendig:**
* Eine neue Latexmk-Version (über MiKTeX-Updates) braucht ein Perl-Modul oder
  eine Perl-Version, die TLPerl nicht hat (Test `I9`/`L1` schlagen fehl).
* Eine Sicherheitslücke in Perl, die bei der Nutzung relevant ist (Latexmk
  verarbeitet nur lokale Dateien des Anwenders – Risiko meist gering).
  Informationsquelle: <https://www.cve.org> (Suche „perl“), `perldelta` neuer
  Perl-Versionen.
* Ein Fehler im Installer.

**Sinnvoll:** einmal pro Jahr nach dem TeX-Live-Release (meist März/April), damit
die enthaltene Perl-Version nicht zu alt wird.

**Nicht nötig:** bei jeder kleinen Änderung im TeX-Live-`tlnet`. Solange
Latexmk funktioniert, kann eine Version jahrelang unverändert bleiben.

## 5. Erkennen, dass eine neue TLPerl-Version verfügbar ist

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly
```

Das Skript lädt den **aktuellen** TeX-Live-Netzwerkinstaller von einem festen
Mirror, prüft dessen GPG-Signatur und vergleicht die enthaltene Perl-Version und
das TeX-Live-Jahr mit `config\upstream.json`. Ausgabe entweder
„Keine neue Perl-Version“ oder „NEUE VERSION VERFÜGBAR“.

Zusätzlich hilfreich: die TeX-Live-Neuigkeiten (<https://tug.org/texlive/>) und
die Ankündigung jedes Jahres-Releases (meist im Frühjahr).

## 6. Update durchführen

### 6.1 Woher kommt das neue Archiv?

Verwenden Sie **nie** die URL des aktuellen `tlnet` als festgelegte Quelle – diese
Datei wird ständig ersetzt. Geeignet sind dauerhaft archivierte Dateien im
TUG-„historic“-Archiv:

| Situation | Dauerhafte URL (Beispiel Jahr 2027) |
|---|---|
| Kurz nach einem neuen TeX-Live-Release | `…/historic/systems/texlive/2027/install-tl.zip` (Release-Schnappschuss) |
| Nachdem das Jahr eingefroren wurde (ca. ein Jahr später) | `…/historic/systems/texlive/2027/tlnet-final/install-tl.zip` (mit eigener signierter Prüfsumme) |

Mirrors des historic-Archivs (beide verwenden):
* `https://ftp.tu-chemnitz.de/pub/tug/historic/systems/texlive/<Jahr>/…`
* `https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/<Jahr>/…`

Im Browser prüfen, ob die Datei existiert (Verzeichnis öffnen).

### 6.2 Prüfsumme ermitteln und Authentizität prüfen

```powershell
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 `
  -Url https://ftp.tu-chemnitz.de/pub/tug/historic/systems/texlive/2027/install-tl.zip `
  -MirrorUrls https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2027/install-tl.zip
```

Das Skript
1. lädt die Datei von allen angegebenen Mirrors und verlangt, dass alle Kopien
   bitidentisch sind,
2. berechnet SHA-256 und Größe,
3. prüft die Authentizität:
   * **direkt**, wenn neben der Datei `install-tl.zip.sha512` und
     `install-tl.zip.sha512.asc` liegen (bei `tlnet-final`), oder
   * **indirekt**: der Inhalt von `tlpkg/tlperl` muss dateiweise identisch sein
     mit dem im aktuellen, GPG-signierten `tlnet`-Installer,
4. ermittelt Schnappschuss-Datum, TeX-Live-Jahr, Perl-Version, Architektur und
   Dateianzahl von `tlpkg/tlperl`,
5. zeigt die neuen Werte für `config\upstream.json` an.

Erst wenn alles passt, mit `-Write` die Konfiguration schreiben (gleicher Aufruf
plus `-Write`). Ohne bestätigte Authentizität verweigert das Skript das
Schreiben.

**Wenn die indirekte Prüfung fehlschlägt** (TeX Live hat TLPerl nach dem
Schnappschuss aktualisiert): entweder warten, bis `tlnet-final` verfügbar ist,
oder beim TL-Release-Schnappschuss des Folgejahres bleiben. Das Wartungswerkzeug
startet Perl erst nach erfolgreicher Prüfung. Das gilt auch für `-CheckOnly`.
Ein fehlender Schlüsselprüfer oder eine ungültige Referenz beendet den Lauf.

**Der TeX-Live-Schlüssel:** liegt in `config\texlive-signing-key.asc`, der
erwartete Fingerabdruck in `config\upstream.json` → `texliveSigningKey`.
Der Signatur-Unterschlüssel läuft jeweils nach gut einem Jahr ab und wird von
TeX Live verlängert. Meldet `gpgv` „key expired“, aktualisieren Sie die Datei:
1. Aus einem frisch geladenen `install-tl.zip` den Ordner `tlpkg/gpg` entpacken.
2. `gpg --homedir <leerer Ordner> --import tlpkg/gpg/pubring.gpg`
3. `gpg --homedir <…> --armor --export C78B82D8C79512F79CC0D7C80D5E5D9106BAB6BC > config\texlive-signing-key.asc`
4. Fingerabdruck **unverändert**? Dann ist alles in Ordnung. Hat sich der
   Primärschlüssel geändert, den neuen Fingerabdruck über eine unabhängige
   Quelle bestätigen (<https://tug.org/texlive/gpg.html> im Browser), bevor Sie
   `fingerprint` ändern.

### 6.3 Welche Konfigurationsdatei?

* `config\upstream.json` → Abschnitt `texlive` (schreibt `update-upstream.ps1`).
* `config\project.json` → `version` erhöhen (Hand).
* `CHANGELOG.md` → neuen Abschnitt schreiben (Hand).
* Neue Latexmk-Module? → `config\required-perl-modules.txt` (siehe Abschnitt 8).
* Perl-Quellcode-Hinweis in `licenses\THIRD-PARTY-NOTICES.md` an die neue
  Perl-Version anpassen (URL + SHA-256 von
  `https://www.cpan.org/src/5.0/perl-X.Y.Z.tar.gz.sha256.txt`).
* Für den Upgrade-Test: `tests\upgrade-baseline\upstream-*.json` kann auf die
  **bisherige** Version zeigen (einfach die alte `config\upstream.json` dorthin
  kopieren und `_comment` anpassen).

## 7. Neuen Installer bauen

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build.ps1
```

Ergebnis: `dist\TLPerl-Setup-….exe` und `dist\TLPerl-Setup-….exe.sha256`.
Downloads werden in `work\downloads` zwischengespeichert (Prüfsumme wird bei
jeder Verwendung erneut geprüft). `work\` und `dist\` sind von Git ausgenommen.

Nützliche Optionen:
* `-SkipFetch` – vorhandenes `work\stage` wiederverwenden (nur beim Arbeiten am
  `.iss`, **nicht** für Releases).
* `-VersionOverride 0.9.0` – andere Installer-Version (nur Tests).
* `-UpstreamConfig <Datei>` – andere Upstream-Konfiguration (nur Tests).
* Meldung „Belegter Ordner ohne passende Staging-Markierung“: `work\stage` stammt
  von einem Build vor dem Review vom 23.12.2026 oder das Repository wurde
  verschoben. Den Ordner löschen (er wird bei jedem Build neu erzeugt).
* `-StageDir <Ordner>` – neuer, leerer oder bereits vom Build markierter
  Arbeitsordner. Die Markierung bindet ihn an seinen absoluten Pfad.
  Beim Test eines solchen Builds denselben Ordner an `test.ps1 -StageDir` übergeben.
* `-SignToolCommand '…'` – signieren (Abschnitt 14).

Der Installer liefert Exitcode 10, wenn nach dem Kopieren der Perl-Selbsttest
oder das Schreiben des Benutzer-PATH fehlschlägt. Die Dateien bleiben installiert
und können regulär deinstalliert werden. Bei fehlgeschlagenem Selbsttest fügt
das Setup keinen PATH-Eintrag hinzu.

Hinweis zur Reproduzierbarkeit: Die **Eingaben** sind vollständig festgelegt
(Archiv-SHA-256, Inno-Setup-Version + SHA-256). Die erzeugte `.exe` ist nicht
bitgenau reproduzierbar (Inno Setup bettet u. a. Zeitstempel ein); ihr Inhalt
(`perl\…`) ist es – das prüft Test `I5`.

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
3. `scripts\test.ps1` ausführen (Tests `I9`, `L1`–`L7`).

## 9. Installations-, Upgrade- und Deinstallationstests

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test.ps1 -PreviousInstaller <alter-Installer.exe>
```

* **Vorsicht:** Der Test installiert/deinstalliert wirklich (für Ihr
  Benutzerkonto) und verändert vorübergehend Ihren Benutzer-PATH. Der
  ursprüngliche Wert wird in `work\tests\path-backup.txt` gesichert und am Ende
  exakt wiederhergestellt. Ist TLPerl bei Ihnen bereits installiert, bricht der
  Test ab (er fasst keine echte Installation an). Am bequemsten in der
  **Windows-Sandbox** oder einer VM testen.
* Einen „alten“ Installer für den Upgrade-Test erhalten Sie
  * vom letzten GitHub-Release, oder
  * per Build mit der Baseline-Konfiguration:
    ```powershell
    powershell -ExecutionPolicy Bypass -File scripts\build.ps1 -UpstreamConfig tests\upgrade-baseline\upstream-tl2025.json -VersionOverride 0.9.0 -StageDir work\stage-baseline -OutputDir work\baseline-dist
    ```
    **Danach** den aktuellen Installer erneut bauen (`build.ps1`), weil der Test
    den Installer mit `work\stage` vergleicht.
* Weitere Schalter: `-DefaultInstallDir` (in `%LOCALAPPDATA%\TLPerl` statt in
  einen Testordner mit Umlauten), `-OtherPerlDir C:\Strawberry\perl\bin`
  (echtes Strawberry Perl statt Simulation), `-Suite Static,Fetch` (ohne
  Installation), `-SkipLatex`.
* Ergebnis: Konsole + `work\test-results\test-report-*.md`.

**Manuelle Prüfung vor jedem Release** (nicht automatisierbar):
1. In der Windows-Sandbox (ohne Perl) MiKTeX installieren.
2. Installer per Doppelklick ausführen: Sprache, Texte, Erfolgsmeldung prüfen.
3. VS Code + LaTeX Workshop installieren, ein Dokument öffnen und speichern →
   PDF entsteht (Rezept „latexmk“).
4. Über „Installierte Apps“ deinstallieren.
5. Ergebnis in `docs/TESTREPORT.md` eintragen.

Windows-Sandbox: „Windows-Features aktivieren oder deaktivieren“ →
„Windows-Sandbox“ (Windows Pro/Enterprise). Jede Sitzung startet sauber.

## 10. Release veröffentlichen

1. Checkliste (Abschnitt 16) abarbeiten.
2. Commit, dann Tag **mit exakt der Version aus `config\project.json`**:
   ```powershell
   git tag v1.1.0
   git push origin main --tags
   ```
3. GitHub Actions baut und testet. Bei Erfolg wird ein **Release-Entwurf**
   (Draft) mit Installer und `.sha256` angelegt.
4. Auf GitHub → Releases → Entwurf öffnen, Text aus `CHANGELOG.md` einfügen,
   Assets kontrollieren (Prüfsumme mit lokalem Build vergleichen ist nicht
   möglich – siehe Reproduzierbarkeit; stattdessen den CI-Testbericht ansehen),
   **Publish**.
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

## 12. Wenn TeX Live die Struktur ändert

Symptome und Abhilfe (alle Prüfungen brechen mit einer klaren Meldung ab):

| Meldung | Ursache | Abhilfe |
|---|---|---|
| `Unerwartete Archivstruktur: erwartet genau einen Wurzelordner` | ZIP-Aufbau geändert | `Get-ZipRootFolder` in `scripts\lib\common.ps1` anpassen |
| `Das Archiv enthaelt keinen Ordner 'tlpkg/tlperl'` | TLPerl verschoben | `texlive.tlperlSubdir` in `config\upstream.json` anpassen (Inhalt mit `Expand-Archive` ansehen) |
| `Unerwartete Dateianzahl` | Dateien hinzugekommen/entfallen | Ursache ansehen (Diff der Dateilisten); wenn plausibel, `update-upstream.ps1` erneut laufen lassen |
| `Pflichtdatei fehlt: perl\bin\perl5xx.dll` / `vcruntime140*.dll` | DLL-Namen geändert (z. B. anderer Compiler) | Liste `$requiredFiles` in `scripts\fetch-tlperl.ps1` anpassen |
| `Modulpruefung fehlgeschlagen` | Modul entfernt | prüfen, ob Latexmk es wirklich braucht; ggf. andere Quelle erwägen |
| `Perl-Architektur … entspricht nicht` | z. B. ARM64-native Build | `expectedArchname` und Installer-Architektur (`.iss`: `ArchitecturesAllowed`) prüfen |
| TeX Live liefert kein TLPerl mehr | grundlegende Änderung | Alternative: `archive/tlperl.windows.tar.xz` aus tlnet (Inhalt identisch, xz-Entpacker nötig) oder Strawberry Perl Portable – Architekturentscheidung neu treffen |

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
   unter **Artifacts** liegen `tlperl-installer` (Installer + `.sha256`) und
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
2. Cache für `work\downloads` (Schlüssel = Hash der Upstream-Konfiguration).
3. `install-build-tools.ps1` (Inno Setup, Hash + Signatur geprüft).
4. `build.ps1` (aktueller Installer) und Baseline-Build für den Upgrade-Test.
5. Entfernt alle Ordner mit `perl.exe` aus dem **System**-PATH des Runners
   (die Runner-Images enthalten Strawberry Perl) – nur so ist „kein Perl
   vorhanden“ prüfbar. Strawberry wird danach im Test `P1` als „anderes Perl“
   verwendet.
6. `tests\ci\install-miktex.ps1` – MiKTeX in der in `tests\ci\miktex.json`
   festgelegten Version, nur Testumgebung. Das MiKTeX-Setup ist **nicht**
   Authenticode-signiert; geprüft wird die auf <https://miktex.org/download>
   veröffentlichte SHA-256. Neue MiKTeX-Version testen: Dateiname, Größe und
   SHA-256 von dieser Seite in `miktex.json` übernehmen. Anschließend
   aktualisiert das Skript MiKTeX auf den aktuellen Paketstand (inkl. Latexmk).
7. `test.ps1 -RequireLatex` mit Upgrade- und Strawberry-Test.
8. Artefakte: `tlperl-installer` (exe + sha256), `test-report`.
9. Bei Tags: Job `release` legt einen **Entwurf** an.

Einschränkung: Der Runner-Benutzer ist Administrator; der Test „ohne
Adminrechte“ ist dort nur eingeschränkt aussagekräftig (der Installer fordert
nie Adminrechte an und schreibt nur nach HKCU – das wird geprüft). Lokal ohne
Adminrechte testen.

Die Aktionen (`actions/checkout@v4` usw.) sind per Versions-Tag eingebunden. Für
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
  -SignToolCommand 'signtool.exe sign /fd sha256 /tr http://timestamp.digicert.com /td sha256 /a $f'
```

`$f` wird von Inno Setup durch die zu signierende Datei ersetzt. Signiert werden
Installer **und** Deinstaller (`SignedUninstaller=yes`). In CI: das
Signaturverfahren des Anbieters als Schritt einfügen und `-SignToolCommand`
übergeben; Zugangsdaten nur als GitHub-Secrets, **nie** im Repository
(`.gitignore` schließt `*.pfx`, `*.p12` aus).

## 15. Dateien im Repository

| Pfad | Zweck |
|---|---|
| `config\upstream.json` | **zentrale** Upstream-Konfiguration (TeX-Live-Archiv, Inno Setup, Schlüssel) |
| `config\project.json` | Projektversion, `appId`, Herausgeber |
| `config\required-perl-modules.txt` | Module, die TLPerl enthalten muss |
| `config\texlive-signing-key.asc` | öffentlicher TeX-Live-Schlüssel |
| `installer\tlperl.iss` | Inno-Setup-Skript (Oberfläche, PATH-Logik, Prüfungen) |
| `installer\README-installed.txt` | Vorlage für die mitinstallierte README |
| `scripts\install-build-tools.ps1` | Inno Setup installieren |
| `scripts\fetch-tlperl.ps1` | Archiv laden, prüfen, TLPerl extrahieren |
| `scripts\build.ps1` | Gesamtbuild |
| `scripts\test.ps1` | automatisierte Tests |
| `scripts\update-upstream.ps1` | neue Upstream-Version ermitteln/prüfen |
| `scripts\lib\common.ps1` | gemeinsame Funktionen |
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
- [ ] Authentizität bestätigt (Ausgabe von `update-upstream.ps1`, Feld `verification`)
- [ ] `config\project.json` → `version` erhöht (SemVer), `appId` **unverändert**
- [ ] `licenses\THIRD-PARTY-NOTICES.md` an Perl-Version angepasst (Quellcode-URL, SHA-256)
- [ ] `config\required-perl-modules.txt` mit aktuellem `latexmk.pl` abgeglichen
- [ ] `CHANGELOG.md` ergänzt
- [ ] `scripts\build.ps1` erfolgreich
- [ ] `scripts\test.ps1 -PreviousInstaller <letztes Release>`: 0 fehlgeschlagen
- [ ] Manuelle Prüfung in sauberer Umgebung (Abschnitt 9): Doppelklick-Installation, VS Code + LaTeX Workshop, Deinstallation
- [ ] `docs\TESTREPORT.md` aktualisiert
- [ ] Commit gepusht, CI manuell gestartet (Abschnitt 13.2) und grün
- [ ] Tag `vX.Y.Z` gepusht, CI grün
- [ ] Release-Entwurf geprüft (Assets, `.sha256`, Text) und veröffentlicht
- [ ] `…/releases/latest` zeigt auf das neue Release
