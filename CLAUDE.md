# Projekt: Perl4LaTeX

## Aktueller Projektstand (Stand: 31.12.2026)

Perl4LaTeX ist ein kleines Perl für Windows, damit Latexmk mit MiKTeX und
VS Code/LaTeX Workshop funktioniert. Bis zum 30.12.2026 hieß das Projekt
„TLPerl-Installer“ und verpackte TLPerl aus TeX Live.

Die ursprüngliche Aufgabenbeschreibung steht ab „Hintergrund“. **Sie ist
in zwei Punkten überholt:** Statt TLPerl wird ein selbst gebautes Perl verpackt, und
der Name (auch Ordner, Dateinamen) ist Perl4LaTeX. Alle übrigen Anforderungen
(Installer-Verhalten, Tests, Doku, Freigabekriterien) gelten weiter.

### Hier weitermachen

Der Umbau liegt auf dem Branch `perl4latex`. Installer, Skripte, Tests und Dokumentation sind umgestellt und lokal getestet. Als Nächstes:

1. Projektbetreiber sieht sich das Ergebnis an; dann Branch in `main` übernehmen.
2. GitHub-Repository umbenennen (`tlperl-installer` → z. B. `perl4latex`), falls
   gewünscht. Dann `projectUrl` in `config/project.json` und die Links in `README.md`,
   `docs/` und `licenses/THIRD-PARTY-NOTICES.md` anpassen und neu bauen.
3. Manuelle Tests 1–3 aus „Noch offen“ durchführen.
4. Veröffentlichung nach dem gleichnamigen Abschnitt.
5. Antwort an die Liste `tex-live@tug.org` entwerfen (Karl Berry, Yukimasa Morimi),
   mit den Erfahrungen aus dem MinGW-Build. Der Projektbetreiber sendet sie selbst.

`antwort.md` im Hauptordner enthält private E-Mails: **nicht committen**.

### Umgesetzt

- Perl 5.44.0 wird aus dem unveränderten CPAN-Quellcode mit WinLibs GCC 16.2.0
  (MinGW-w64, UCRT) gebaut, Laufzeitbibliotheken statisch eingebunden. Nur DLLs, die zu
  Windows gehören. Alle Versionen und Prüfsummen: `config/upstream.json`.
- Skripte: `install-build-tools.ps1` (Inno Setup) → `build.ps1`, das
  `build-perl.ps1` (kompilieren) und `stage-perl.ps1` (prüfen, Lizenzen) aufruft →
  `test.ps1`. Wartung: `update-upstream.ps1`. Beschreibung: `docs/MAINTENANCE.md`.
- Installer: `installer/perl4latex.iss`, Inno Setup 7.1.1, AppId
  `{9B5C1498-2815-4BCB-9B30-BD5D00CE24CD}` (**niemals ändern**; am 31.12.2026 mit dem
  neuen Namen einmalig neu vergeben, weil noch nichts veröffentlicht war).
  Ergebnis: `dist/Perl4LaTeX-Setup-1.0.0-perl5.44.0-x64.exe` (7,4 MB).
- Perls eigene Testsuite: bestanden (2945 Dateien, 1 389 944 Tests, 27 Minuten).
- Automatisierte Tests lokal (31.12.2026, Windows 10, ohne Adminrechte, MiKTeX 26.5):
  48/48 bestanden, dazu Standardordner 33/33. Details: `docs/TESTREPORT.md`.
- Drei Zusatzmodule von CPAN (YAML::Tiny, File::HomeDir, File::Which), damit auch
  `latexindent` funktioniert (Wunsch des Projektbetreibers); `stage-perl.ps1` ergänzt sie.
- CI (`.github/workflows/build.yml`) ist angepasst, aber mit dem neuen Build **noch
  nie gelaufen**. Läuft nur bei Tags `v*` und manuell.
- GitHub-Repository (privat): <https://github.com/terben/tlperl-installer>,
  Remote `origin` per SSH. Für dieses Repository ist lokal
  `core.sshCommand = C:/Windows/System32/OpenSSH/ssh.exe` gesetzt, weil nur das
  Windows-OpenSSH den Schlüssel aus dem Windows-`ssh-agent` nutzt.
- Commits von Claude haben `Claude <noreply@anthropic.com>` als Autor und den
  Projektbetreiber als Committer und Co-Autor. README enthält „AI Assistance“.

### Wichtige Erkenntnisse (für künftige Arbeit)

- Perl funktioniert nicht in Pfaden mit Zeichen außerhalb der
  Windows-ANSI-Codepage (z. B. `Ω`, `中`). Der Installer lehnt solche Ordner ab.
  Leerzeichen, Umlaute und `ß` funktionieren. **Bauen** lässt sich Perl dagegen nur
  in Ordnern ohne Leerzeichen und Sonderzeichen.
- Ist `NoDefaultCurrentDirectoryInExePath` gesetzt, scheitern Build und Testsuite von
  Perl. `build-perl.ps1` entfernt die Variable für den Build.
- Perl schreibt Benutzernamen und Build-Ordner in seine Konfiguration. `build-perl.ps1`
  setzt neutrale Werte, `stage-perl.ps1` prüft auf Spuren.
- Perl installiert seine Dateien schreibgeschützt; `stage-perl.ps1` hebt das auf.
- Jede Änderung an `build-perl.ps1` oder `relocate-config.pl` (auch an Kommentaren)
  führt zu einem neuen Perl-Build (etwa 6 Minuten), weil die Kennung davon abhängt.
- `.ps1`- und `.iss`-Dateien müssen UTF-8 mit BOM und CRLF sein, sonst
  verstümmeln PowerShell 5.1 bzw. Inno Setup die Umlaute. Test `S3` prüft das.
- `scripts/test.ps1` installiert wirklich für den aktuellen Benutzer und
  verändert vorübergehend den Benutzer-PATH. Der Wert wird gesichert und exakt
  wiederhergestellt. Ist Perl4LaTeX bereits installiert, bricht der Test ab. Eine
  Installation des Projektbetreibers nicht ungefragt entfernen; dann laufen nur
  `scripts\test.ps1 -Suite Static,Stage`.
- Der Upgrade-Test braucht einen älteren Installer. Er wird mit
  `tests/upgrade-baseline/upstream-perl5.42.json` gebaut (Perl 5.42.3); siehe
  `docs/MAINTENANCE.md`, Abschnitt 9.
- Der Build verweigert ein belegtes `work\stage` ohne `.perl4latex-stage`.
- GitHub-Runner haben Strawberry Perl, Inno Setup 6 und mehrere `curl.exe`
  vorinstalliert. Programme deshalb nie ungeprüft aus dem PATH nehmen.
- In `[Code]` nur `SuppressibleMsgBox` verwenden: Ein normales `MsgBox` blockiert
  stille Installationen trotz `/SUPPRESSMSGBOXES`.
- Ohne Konsole bricht Windows PowerShell die Ausgabe nach 120 Zeichen um, auch
  mitten im Wort. Tests, die Meldungstexte prüfen, müssen Umbrüche ignorieren.
- tug.org blockiert automatisierte Abrufe (HTTP 403). Diese Sperre nicht umgehen.

### Noch offen bis zum ersten Release (v1.0.0)

Freigabekriterien aus Abschnitt 13, die noch nicht erfüllt sind:

1. Manueller GUI-Test: Doppelklick-Installation, Sprachwahl DE/EN, Ordnerseite,
   Hinweis auf ein anderes Perl, Fehlermeldung bei ungeeignetem Ordner,
   Erfolgsmeldung, Deinstallation über „Einstellungen → Apps“. Bisher lief
   alles nur still (`/VERYSILENT`).
2. VS Code + LaTeX Workshop: Dokument speichern, und das PDF entsteht. Bisher ist
   nur das Latexmk-Kommando von LaTeX Workshop nachgestellt (Test L6).
3. Ende-zu-Ende-Test in sauberer Umgebung (Windows-Sandbox/VM ohne Perl):
   MiKTeX frisch installieren, dann Perl4LaTeX, Prüfung, VS Code, Upgrade,
   Deinstallation.
4. Ergebnisse von 1–3 in `docs/TESTREPORT.md` eintragen und Freigabestatus anpassen.
5. Vor dem Release-Tag die CI manuell starten. Der Release-Job (Tag → Entwurf)
   ist noch nie gelaufen.

**Bis das Repository öffentlich ist, keine CI starten** (Actions-Limit des
Projektbetreibers).

### Entscheidungen

- Das Projekt bleibt **deutsch**; die Oberfläche des Installers ist zweisprachig.
- Es ist **nicht an das Lehrbuch gebunden**, sondern eine allgemeine Lösung.
- Copyright-Inhaber und Herausgeber (`publisher`): Thomas Erben, alleiniger Maintainer.
- README ist auf Anwender ausgerichtet und sagt gleich am Anfang, wofür das Paket ist.
- Perl wird unter der Artistic License weitergegeben, der Perl-Quellcode liegt
  Releases nicht bei (Details und Auslegungsfrage: `docs/LICENSING.md`).
- Eigener Build statt TLPerl, weil die Weitergabe der Microsoft-DLLs in TLPerl nicht
  sicher geklärt werden konnte. Anfänger sollen nichts zusätzlich installieren müssen.

### Veröffentlichung

Das Repository wird später öffentlich; es wird **kein** zweites angelegt.

1. Entscheiden, ob die E-Mail-Adresse in den Commits öffentlich sichtbar sein soll.
2. Historie auf Geheimnisse prüfen, Repository öffentlich stellen (sonst sind
   die Releases nicht herunterladbar). Dann ggf. die CI-Auslöser wieder auf Push
   stellen (`MAINTENANCE.md`, 13.3).
3. CI manuell starten (`gh workflow run build.yml --ref main`). Erst wenn sie
   grün ist, weiter.
4. Release-Ablauf in `docs/MAINTENANCE.md` (Abschnitte 10 und 16) befolgen: Tag
   `v1.0.0` pushen, die CI legt einen Release-Entwurf an, prüfen, veröffentlichen.

Kleinkram: Die lokalen Branches `backup-before-author-rewrite` und
`backup-before-split`, der Ordner `D:\perl-probebau` (Probebau) und alte Ordner in
`work\` können nach Rücksprache gelöscht werden.

Nicht getestet und optional: Windows 11, ARM64, systemweit installiertes MiKTeX,
signierter Installer (Signatur ist vorbereitet, siehe `docs/MAINTENANCE.md`,
Abschnitt 14).

## Hintergrund

Unter Windows ist Visual Studio Code mit LaTeX Workshop, MiKTeX und Latexmk eine verbreitete Entwicklungsumgebung für LaTeX.

Latexmk benötigt einen Perl-Interpreter. MiKTeX liefert unter Windows keinen solchen Interpreter mit. Die Installation einer vollständigen Strawberry-Perl-Entwicklungsumgebung ist für diesen Anwendungsfall unverhältnismäßig.

TeX Live enthält mit TLPerl bereits eine kompakte Perl-Laufzeitumgebung, die grundsätzlich für Latexmk geeignet sein sollte.

Ich möchte daher einen eigenständigen Windows-Installer für TLPerl entwickeln und allgemein zur Verfügung stellen.

## Übergeordnetes Ziel

Entwickle ein vollständiges, robustes, gut dokumentiertes und langfristig wartbares Softwareprojekt, mit dem sich Windows-Installer für TLPerl erstellen lassen.

Priorisiere folgende Eigenschaften:

1. Einfache Installation für technisch unerfahrene Anwender.
2. Langfristige Wartbarkeit für mich als Projektbetreiber.
3. Möglichst wenige Abhängigkeiten.
4. Sicherheit und Zuverlässigkeit.
5. Reproduzierbare und automatisierbare Erstellung neuer Installer.
6. Verständlicher, überschaubarer Quellcode.

Vermeide unnötiges Overengineering.

## 1. Vorbereitende Recherche

Überprüfe anhand aktueller offizieller Quellen:

- Wie TLPerl aktuell innerhalb von TeX Live bereitgestellt wird.
- Ob TLPerl vollständig aus dem TeX-Live-Netzwerkinstaller extrahiert werden kann.
- Welche Dateien und Verzeichnisse für eine eigenständige, portable Laufzeitumgebung benötigt werden.
- Ob TLPerl außerhalb einer TeX-Live-Installation mit MiKTeX und Latexmk funktioniert.
- Welche Windows-Versionen und Prozessorarchitekturen unterstützt werden.
- Welche Lizenzbedingungen bei der Weiterverteilung einzuhalten sind.

Verwende möglichst offizielle Quellen von TeX Live, TUG, CTAN, Perl und MiKTeX.

Dokumentiere deine Erkenntnisse und die Quellen im Repository. Gehe nicht ungeprüft von den Annahmen dieser Aufgabenbeschreibung aus.

Insbesondere darf keine vollständige TeX-Live-Installation erforderlich sein.

## 2. Windows-Installer

Verwende vorzugsweise Inno Setup zur Erstellung eines eigenständigen EXE-Installers. Falls eine andere Technologie für die Anforderungen wesentlich besser geeignet ist, begründe diese Entscheidung vor der Implementierung.

Der Installer soll:

- TLPerl vollständig enthalten und offline installierbar sein.
- Unter aktuellen unterstützten Windows-Versionen funktionieren.
- Keine Administratorrechte benötigen.
- Keine zusätzliche Laufzeitumgebung voraussetzen.
- Standardmäßig nach `%LOCALAPPDATA%\TLPerl` installieren.
- Den benötigten bin-Ordner automatisch zum Benutzer-PATH hinzufügen.
- Vorhandene PATH-Einträge unverändert erhalten.
- Doppelte PATH-Einträge vermeiden.
- Bereits vorhandene Perl-Installationen erkennen.
- Andere Perl-Installationen weder überschreiben noch ungefragt deaktivieren.
- Eine erneute Installation und ein Upgrade sauber unterstützen.
- Eine reguläre Deinstallation über die Windows-Einstellungen ermöglichen.
- Bei der Deinstallation ausschließlich die eigenen Dateien und selbst hinzugefügten PATH-Einträge entfernen.
- Keine Änderungen an MiKTeX, TeX Live, VS Code oder anderen Anwendungen vornehmen.

Berücksichtige insbesondere Installationspfade mit Leerzeichen, Umlauten und anderen Unicode-Zeichen.

Der Installer soll eine verständliche, minimalistische Benutzeroberfläche auf Deutsch und Englisch haben.

Am Ende der Installation soll eine leicht verständliche Erfolgsmeldung erscheinen. Falls VS Code oder andere Anwendungen neu gestartet werden müssen, soll darauf hingewiesen werden.

## 3. Automatisierte Beschaffung von TLPerl

Erstelle ein Build-Skript, vorzugsweise in PowerShell, das:

1. Den offiziellen TeX-Live-Netzwerkinstaller herunterlädt.
2. Die Integrität der heruntergeladenen Datei überprüft.
3. Ausschließlich die benötigte TLPerl-Umgebung extrahiert.
4. Die Versionsnummer des enthaltenen Perl-Interpreters ermittelt.
5. Die benötigten Dateien und Module auf Vollständigkeit überprüft.
6. Die erforderlichen Lizenz- und Copyright-Dateien bereitstellt.
7. Den Windows-Installer erzeugt.
8. Eine SHA-256-Prüfsumme für den fertigen Installer erzeugt.

Verwende für veröffentlichte Builds eine explizit festgelegte Upstream-Version beziehungsweise einen eindeutig identifizierten Download mit festgelegter Prüfsumme.

Erfinde keine Prüfsummen und behaupte keine kryptografische Authentizitätsprüfung, wenn hierfür keine geeigneten Upstream-Informationen verfügbar sind.

Gestalte die Aktualisierung auf neue TeX-Live- beziehungsweise TLPerl-Versionen möglichst einfach. Upstream-URLs, Versionen und Prüfsummen sollen zentral in einer dafür vorgesehenen Konfigurationsdatei gepflegt werden.

Trenne die Beschaffung neuer Upstream-Versionen vom eigentlichen reproduzierbaren Release-Build.

## 4. Projektstruktur

Entwickle eine einfache und nachvollziehbare Projektstruktur, beispielsweise:

```text
tlperl-installer/
├── installer/
│   └── tlperl.iss
├── scripts/
│   ├── fetch-tlperl.ps1
│   ├── build.ps1
│   └── test.ps1
├── config/
│   └── upstream.json
├── tests/
├── docs/
│   ├── INSTALLATION.md
│   ├── MAINTENANCE.md
│   └── TROUBLESHOOTING.md
├── licenses/
├── .github/
│   └── workflows/
├── README.md
├── CHANGELOG.md
├── LICENSE
└── .gitignore
```

Du darfst die Struktur begründet vereinfachen oder verändern.

Generierte Dateien, heruntergeladene Archive, extrahierte Perl-Distributionen und Installer sollen nicht versehentlich in Git eingecheckt werden.

## 5. Versionsverwaltung

Unterscheide klar zwischen:

- der Version meines Installer-Projekts,
- der enthaltenen Perl-Version,
- der zugrunde liegenden TeX-Live-Version beziehungsweise dem Upstream-Archiv.

Verwende für das Installer-Projekt eine nachvollziehbare Versionsstrategie.

Der Dateiname des fertigen Installers soll die relevanten Versionsinformationen und die unterstützte Architektur enthalten.

Neue Installer-Versionen sollen als Upgrade der bisherigen Installation erkannt werden. Verwende dazu eine dauerhaft stabile Installer-Identität.

Achte darauf, dass beim Upgrade auf eine neue Perl-Version keine inkompatiblen oder veralteten Dateien aus der vorherigen Installation übrig bleiben.

## 6. Tests und Qualitätssicherung

Erstelle automatisierte Tests, soweit dies sinnvoll möglich ist.

Überprüfe mindestens:

- Erfolgreiche Installation ohne Administratorrechte.
- Ausführung von `perl -v`.
- Verfügbarkeit der von Latexmk benötigten Perl-Module.
- Ausführung von `latexmk -v` bei installiertem MiKTeX.
- Kompilierung eines einfachen LuaLaTeX-Dokuments.
- Kompilierung eines Dokuments mit Inhaltsverzeichnis und Querverweisen.
- Kompilierung eines Dokuments mit biblatex und Biber.
- Verwendung eines separaten Build-Verzeichnisses.
- Verarbeitung von Dateipfaden mit Leerzeichen und Umlauten.
- Wiederholte Installation.
- Upgrade einer bestehenden Installation.
- Verhalten bei bereits installiertem Strawberry Perl.
- Installation mit bestehendem Benutzer-PATH.
- Vollständige und saubere Deinstallation.
- Fehlerbehandlung bei beschädigten oder unvollständigen Upstream-Archiven.

Prüfe auch, ob MiKTeX den über den Benutzer-PATH verfügbaren Perl-Interpreter tatsächlich findet.

Für Integrationstests darf MiKTeX in einer separaten Windows-Testumgebung installiert werden. MiKTeX selbst soll aber nicht Bestandteil des TLPerl-Installers werden.

Unterscheide im abschließenden Bericht ausdrücklich zwischen tatsächlich ausgeführten Tests und lediglich vorgesehenen oder noch manuell durchzuführenden Tests.

## 7. Automatisierung mit GitHub Actions

Erstelle möglichst einen einfachen GitHub-Actions-Workflow, der auf einem Windows-Runner:

- die festgelegte TLPerl-Version herunterlädt,
- die Integrität der Dateien prüft,
- den Installer baut,
- automatisierte Tests ausführt,
- den Installer und seine SHA-256-Prüfsumme als Build-Artefakte bereitstellt.

Bei einem Versions-Tag soll optional ein GitHub Release erstellt werden können.

Der Workflow soll auch ohne kostenpflichtige Dienste nutzbar sein.

Berücksichtige die Möglichkeit, später eine digitale Code-Signatur zu integrieren. Das Projekt muss aber auch ohne vorhandenes Signaturzertifikat gebaut und getestet werden können.

Dokumentiere den Unterschied zwischen signierten und unsignierten Installern und mögliche Windows-SmartScreen-Hinweise. Sicherheitsmechanismen sollen nicht umgangen oder deaktiviert werden.

## 8. Lizenzierung

Recherchiere sorgfältig die Lizenzbedingungen aller weiterverteilten Bestandteile.

Stelle insbesondere sicher, dass:

- die Lizenztexte der enthaltenen Perl-Komponenten verfügbar sind,
- Copyright-Hinweise erhalten bleiben,
- gegebenenfalls erforderliche Quellcodeinformationen oder Quellcodebereitstellungen berücksichtigt werden,
- keine falschen Aussagen über die Lizenzierung des Gesamtpakets gemacht werden.

Dokumentiere offene lizenzrechtliche Fragen ausdrücklich.

Der eigene Installer-Quellcode soll möglichst unter einer einfachen Open-Source-Lizenz stehen, beispielsweise MIT, sofern dies mit den übrigen Anforderungen vereinbar ist.

## 9. Dokumentation für Anwender

Erstelle eine kurze deutschsprachige Installationsanleitung, die für LaTeX-Anfänger verständlich ist.

Der Anwender soll im Normalfall nur:

1. Den Installer herunterladen.
2. Den Installer ausführen.
3. VS Code neu starten.

Außerdem soll die Anleitung eine einfache Möglichkeit zur Überprüfung der Installation enthalten:

```powershell
perl -v
latexmk -v
```

Dokumentiere häufige Probleme und ihre Lösungen, insbesondere konkurrierende Perl-Installationen und nicht aktualisierte Umgebungsvariablen.

## 10. Wartungsanleitung für mich als Projektbetreiber

Dieser Punkt ist besonders wichtig.

Erstelle eine ausführliche, eigenständige deutschsprachige Datei `docs/MAINTENANCE.md`.

Die Anleitung soll auch in mehreren Jahren verständlich sein, wenn ich mich nicht mehr an die ursprüngliche Implementierung erinnere.

Beschreibe Schritt für Schritt:

- Welche Werkzeuge ich für einen lokalen Build benötige.
- Wie ich erkenne, dass eine neue TLPerl-Version verfügbar ist.
- Woher ich das neue Upstream-Archiv beziehe.
- Wie ich die Prüfsumme ermittle und überprüfe.
- Welche Konfigurationsdatei ich aktualisieren muss.
- Wie ich einen neuen Installer erstelle.
- Wie ich die Kompatibilität mit aktuellen MiKTeX- und Latexmk-Versionen prüfe.
- Wie ich die Installations-, Upgrade- und Deinstallationstests durchführe.
- Wie ich einen neuen Release veröffentliche.
- Wie ich gegebenenfalls zu einer vorherigen funktionierenden Version zurückkehre.
- Was zu tun ist, falls TeX Live die interne Verzeichnisstruktur verändert.
- Wie die GitHub-Actions-Automatisierung funktioniert.
- Wann überhaupt ein Update sinnvoll beziehungsweise notwendig ist.
- Wie ich die digitale Signierung später einrichten kann.

Ergänze am Ende eine kompakte Release-Checkliste zum Abhaken.

Das langfristige Ziel ist, dass ein gewöhnliches Update nur die Aktualisierung weniger Konfigurationswerte und die Ausführung eines Build-Skripts beziehungsweise eines CI-Workflows erfordert.

## 11. Vorgehensweise

Arbeite eigenständig und strukturiert.

1. Recherchiere zunächst die technischen Voraussetzungen.
2. Erstelle einen kurzen Implementierungsplan.
3. Implementiere das vollständige Projekt.
4. Führe die verfügbaren Tests durch.
5. Behebe festgestellte Probleme.
6. Vervollständige die Dokumentation.
7. Prüfe abschließend das gesamte Repository auf Wartbarkeit und Verständlichkeit.

Falls die aktuelle Entwicklungsumgebung keine Windows-Installer erzeugen oder testen kann, implementiere trotzdem alle notwendigen Build-Dateien und CI-Workflows. Kennzeichne klar, welche Schritte noch auf einem Windows-System ausgeführt werden müssen.

Liefere keine bloße Konzeptbeschreibung, sondern ein vollständiges Softwareprojekt.

## 12. Abschlussbericht

Gib am Ende eine übersichtliche Zusammenfassung mit:

- der gewählten Architektur,
- den erstellten Dateien,
- den genauen Build-Befehlen,
- dem Speicherort des erzeugten Installers,
- den durchgeführten Tests und ihren Ergebnissen,
- bekannten Einschränkungen,
- offenen Fragen,
- dem zukünftig erforderlichen Wartungsaufwand.

Bevorzuge eine kleine, robuste und verständliche Lösung gegenüber einer umfangreichen, komplexen Implementierung.

## 13. Verbindliche Freigabekriterien

Betrachte das Projekt erst dann als fertiggestellt, wenn der Installer erfolgreich gebaut und tatsächlich unter Windows getestet wurde.

Ein erfolgreicher Build allein ist kein ausreichender Funktionsnachweis.

Führe insbesondere vollständige End-to-End-Tests in einer möglichst sauberen Windows-Testumgebung durch, in der zuvor kein Perl installiert war.

Teste den gesamten Ablauf aus Sicht eines technisch unerfahrenen Anwenders:

1. Installation von MiKTeX.
2. Installation von TLPerl mit dem erstellten Installer.
3. Überprüfung von Perl und Latexmk.
4. Integration in VS Code mit LaTeX Workshop.
5. Erfolgreiche Kompilierung repräsentativer LaTeX-Dokumente.
6. Upgrade und anschließende Deinstallation.

Behebe alle festgestellten Fehler und wiederhole nach jeder relevanten Änderung die betroffenen Tests. Führe vor der endgültigen Freigabe sämtliche automatisierten Tests erneut aus.

Überprüfe außerdem die Sicherheitsaspekte, Fehlerbehandlung, Lizenzkonformität und Wartbarkeit des Projekts.

Ein fehlgeschlagener Test darf nicht dadurch umgangen werden, dass der Test entfernt, abgeschwächt oder deaktiviert wird.

Erstelle abschließend einen dokumentierten Testbericht mit Testumgebung, Testfällen, erwarteten und tatsächlichen Ergebnissen sowie bekannten Einschränkungen.

Falls dir keine geeignete Windows-Testumgebung zur Verfügung steht, nutze nach Möglichkeit einen Windows-CI-Runner. Kennzeichne alle verbleibenden ungetesteten Funktionen ausdrücklich.

Liefere keinen ungetesteten Installer als produktionsreif aus. Melde transparent, wenn die Freigabekriterien noch nicht vollständig erfüllt sind.
