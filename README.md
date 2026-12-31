# Perl4LaTeX

**Ein kleines Perl für Windows, damit LaTeX mit MiKTeX und Visual Studio Code funktioniert.**

Sie schreiben LaTeX-Dokumente mit [VS Code](https://code.visualstudio.com/),
[LaTeX Workshop](https://marketplace.visualstudio.com/items?itemName=James-Yu.latex-workshop)
und [MiKTeX](https://miktex.org/)? Dann brauchen Sie zusätzlich Perl, denn das
Programm [Latexmk](https://ctan.org/pkg/latexmk), das Ihre Dokumente übersetzt,
ist in Perl geschrieben. MiKTeX bringt kein Perl mit. Perl4LaTeX schließt genau
diese Lücke: herunterladen, ausführen, VS Code neu starten, fertig.

**Sie brauchen Perl4LaTeX nicht**, wenn Sie TeX Live verwenden oder bereits ein
anderes Perl installiert haben, zum Beispiel [Strawberry Perl](https://strawberryperl.com/).

## Perl4LaTeX in Kürze

* Eine Datei (≈ 8 MB), alles enthalten, funktioniert ohne Internetverbindung
* Auch das Formatieren mit `latexindent` funktioniert
* Keine Administratorrechte, keine weiteren Programme nötig
* Installiert nach `%LOCALAPPDATA%\Perl4LaTeX`, ergänzt den Benutzer-PATH
* Lässt andere Perl-Installationen, MiKTeX und VS Code unangetastet
* Sauberes Upgrade und Deinstallation über die Windows-Einstellungen
* Oberfläche Deutsch/Englisch

> Inoffiziell: kein Produkt der Perl-Entwickler, von MiKTeX oder TeX Live.

## Installation

Voraussetzung: Windows 10 oder 11 (64 Bit). MiKTeX kann vorher oder nachher
installiert werden.

1. Unter [Neueste Version](https://github.com/terben/tlperl-installer/releases/latest)
   die Datei `Perl4LaTeX-Setup-…-x64.exe` herunterladen.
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

## Für Entwickler

Perl wird aus dem unveränderten offiziellen Quellcode mit GCC (MinGW-w64)
gebaut und mit Inno Setup verpackt. Quellcode und Compiler sind mit Version und
Prüfsumme festgelegt. Auf einem Windows-Rechner genügen zwei Befehle:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install-build-tools.ps1
powershell -ExecutionPolicy Bypass -File scripts\build.ps1
```

* Bauen, testen, aktualisieren und veröffentlichen:
  [docs/MAINTENANCE.md](docs/MAINTENANCE.md)
* Technische Hintergründe und Quellen: [docs/RESEARCH.md](docs/RESEARCH.md)
* Testbericht: [docs/TESTREPORT.md](docs/TESTREPORT.md)
* Änderungen und enthaltene Versionen: [CHANGELOG.md](CHANGELOG.md)

## Lizenz

Der Projektcode steht unter der [MIT-Lizenz](LICENSE). **Sie gilt nicht für
Perl und die übrigen weiterverteilten Komponenten**, siehe
[licenses/THIRD-PARTY-NOTICES.md](licenses/THIRD-PARTY-NOTICES.md) und
[docs/LICENSING.md](docs/LICENSING.md).

## AI Assistance

Dieses Projekt ist mit Unterstützung von **Claude** (Modelle Claude Opus 5.5 und
Opus 5.6 von Anthropic, eingesetzt über Claude Code) entstanden. OpenAI Codex hat
ein Code-Review durchgeführt und daraus entstandene Änderungen umgesetzt.
