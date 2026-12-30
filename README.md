# TLPerl-Installer für Windows

## Hintergrund

Wer unter Windows LaTeX-Dokumente mit
[Visual Studio Code](https://code.visualstudio.com/) und der Erweiterung
[LaTeX Workshop](https://marketplace.visualstudio.com/items?itemName=James-Yu.latex-workshop)
schreibt, braucht neben der LaTeX-Distribution [MiKTeX](https://miktex.org/) auch
die Programmiersprache Perl. Übliche Perl-Distributionen für Windows, z. B.
[Strawberry Perl](https://strawberryperl.com/), installieren mehrere hundert MB,
die hierfür größtenteils nicht benötigt werden. Dieser kleine Installer
richtet stattdessen nur **TLPerl** ein.

## TLPerl in Kürze

TLPerl (TeX Live Perl) ist die kompakte Perl-Laufzeitumgebung von
[TeX Live](https://tug.org/texlive/). Mit ihr funktioniert
[Latexmk](https://ctan.org/pkg/latexmk) zusammen mit MiKTeX. LaTeX Workshop
verwendet Latexmk, um alle nötigen LaTeX-Läufe automatisch auszuführen.

**Hinweis:** Wenn Sie TeX Live statt MiKTeX verwenden, benötigen Sie diesen
Installer **nicht**. TeX Live bringt TLPerl bereits mit.

* Offline-Installer (≈ 9 MB), keine Administratorrechte, keine weiteren Abhängigkeiten
* Installiert nach `%LOCALAPPDATA%\TLPerl`, ergänzt den Benutzer-PATH
* Lässt andere Perl-Installationen, MiKTeX und VS Code unangetastet
* Sauberes Upgrade und Deinstallation über die Windows-Einstellungen
* Oberfläche Deutsch/Englisch

> Inoffiziell: kein Produkt von TeX Live/TUG, Perl oder MiKTeX.

## Installation

Voraussetzung: Windows 10 oder 11 (64 Bit) mit installiertem MiKTeX.

1. Unter [Neueste Version](https://github.com/terben/tlperl-installer/releases/latest)
   die Datei `TLPerl-Setup-…-x64.exe` herunterladen.
2. Die Datei ausführen und den Anweisungen folgen.
3. Alle VS-Code-Fenster schließen und VS Code neu starten.

Zur Kontrolle in einem **neuen** PowerShell-Fenster eingeben:

```powershell
perl -v
latexmk -v
```

Beide Befehle sollten eine Versionsnummer ausgeben.

* Ausführliche Anleitung, auch zur Windows-Warnung beim Start, zum Aktualisieren
  und Deinstallieren: [docs/INSTALLATION.md](docs/INSTALLATION.md)
* Hilfe bei Problemen: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)

## Pflege des Pakets

* Installer bauen, testen, aktualisieren und veröffentlichen:
  [docs/MAINTENANCE.md](docs/MAINTENANCE.md)
* Technische Hintergründe und Quellen: [docs/RESEARCH.md](docs/RESEARCH.md)
* Testbericht: [docs/TESTREPORT.md](docs/TESTREPORT.md)
* Änderungen und enthaltene Versionen: [CHANGELOG.md](CHANGELOG.md)

## Lizenz

Der Projektcode steht unter der [MIT-Lizenz](LICENSE). **Sie gilt nicht für
Perl/TLPerl und die übrigen weiterverteilten Komponenten** – siehe
[licenses/THIRD-PARTY-NOTICES.md](licenses/THIRD-PARTY-NOTICES.md) und
[docs/LICENSING.md](docs/LICENSING.md).

## AI Assistance

Dieses Projekt ist mit Unterstützung von **Claude** (Modell Claude Opus 5.5 von
Anthropic, eingesetzt über Claude Code) entstanden. OpenAI Codex hat ein
Code-Review durchgeführt und daraus entstandene Änderungen umgesetzt.
