# Perl4LaTeX installieren – Anleitung

**Wozu?** MiKTeX bringt unter Windows kein Perl mit. Das Programm **Latexmk**,
das VS Code (LaTeX Workshop) zum Übersetzen Ihrer Dokumente verwendet, braucht
aber Perl. Perl4LaTeX ist ein kleines, fertiges Perl genau dafür.

**Voraussetzungen:** Windows 10 oder 11 (64 Bit). MiKTeX kann vorher oder nachher
installiert werden.
Administratorrechte sind **nicht** nötig.

## In drei Schritten

1. **Herunterladen:** Laden Sie die Datei `Perl4LaTeX-Setup-…-x64.exe` von der
   [Release-Seite](https://github.com/terben/perl4latex/releases/latest) herunter.
2. **Ausführen:** Doppelklick auf die Datei. Klicken Sie auf **Weiter** und
   **Installieren**. Den vorgeschlagenen Ordner können Sie übernehmen.
3. **VS Code neu starten:** Schließen Sie **alle** VS-Code-Fenster und starten Sie
   VS Code neu. Fertig.

### Falls Windows warnt („Der Computer wurde durch Windows geschützt“)

Der Installer ist (noch) nicht digital signiert. Windows SmartScreen zeigt dann
bei neuen Programmen eine Warnung. Prüfen Sie, dass Sie die Datei von der oben
verlinkten Release-Seite geladen haben, klicken Sie auf **Weitere Informationen**
und dann auf **Trotzdem ausführen**.

Wer ganz sicher gehen will, vergleicht die Prüfsumme (Wert aus der
`.sha256`-Datei neben dem Download) in PowerShell:

```powershell
Get-FileHash .\Perl4LaTeX-Setup-1.0.0-perl5.44.0-x64.exe
```

## Installation prüfen

Öffnen Sie ein **neues** PowerShell-Fenster (Startmenü → „PowerShell“) und geben
Sie ein:

```powershell
perl -v
```

Erwartet: `This is perl 5, version 44 …`. Das funktioniert direkt nach der Installation
von Perl4LaTeX.

Ist auch **MiKTeX** installiert, prüfen Sie zusätzlich Latexmk:

```powershell
latexmk -v
```

Erwartet: `Latexmk, John Collins, … Version 4.…`. Fehlt MiKTeX noch, wird `latexmk` nicht
gefunden. Das ist dann kein Fehler von Perl4LaTeX.

## Was macht der Installer genau?

* Er kopiert Perl4LaTeX nach `%LOCALAPPDATA%\Perl4LaTeX` (also z. B.
  `C:\Users\IhrName\AppData\Local\Perl4LaTeX`).
* Er fügt den Ordner `…\Perl4LaTeX\perl\bin` **am Ende** des PATH Ihres
  Benutzerkontos hinzu. Bestehende Einträge bleiben unverändert.
* Er verändert **nichts** an MiKTeX, VS Code oder anderen Programmen. Ist schon
  ein anderes Perl vorhanden (z. B. Strawberry Perl), bleibt es unangetastet und
  weiterhin vorrangig.

## Aktualisieren

Einfach die neue Version des Installers ausführen. Die alte Version wird dabei
sauber ersetzt.

Nur wenn Sie selbst Dateien in den Perl4LaTeX-Ordner gelegt haben, hält das Setup an
und nennt die betreffende Datei. Verschieben Sie sie an einen anderen Ort und
starten Sie das Setup erneut.

**Achtung:** Haben Sie mitgelieferte Dateien selbst **verändert**, gehen diese Änderungen
beim Aktualisieren ohne Rückfrage verloren. Sichern Sie sie vorher an einem anderen Ort.

## Deinstallieren

**Einstellungen → Apps → Installierte Apps → Perl4LaTeX → Deinstallieren.**
Entfernt werden nur die Dateien von Perl4LaTeX und der vom Installer selbst
hinzugefügte PATH-Eintrag.

## Probleme?

Siehe [TROUBLESHOOTING.md](TROUBLESHOOTING.md).
