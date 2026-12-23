# TLPerl installieren – Anleitung für Leserinnen und Leser

**Wozu?** MiKTeX bringt unter Windows kein Perl mit. Das Programm **Latexmk**,
das VS Code (LaTeX Workshop) zum Übersetzen Ihrer Dokumente verwendet, braucht
aber Perl. TLPerl ist eine kleine, fertige Perl-Umgebung aus TeX Live – genau
dafür.

**Voraussetzungen:** Windows 10 oder 11 (64 Bit), MiKTeX ist bereits installiert.
Administratorrechte sind **nicht** nötig.

## In drei Schritten

1. **Herunterladen:** Laden Sie die Datei
   `TLPerl-Setup-…-x64.exe` herunter (Link im Buch bzw. auf der Release-Seite).
2. **Ausführen:** Doppelklick auf die Datei. Klicken Sie auf **Weiter** und
   **Installieren**. Den vorgeschlagenen Ordner können Sie übernehmen.
3. **VS Code neu starten:** Schließen Sie **alle** VS-Code-Fenster und starten Sie
   VS Code neu. Fertig.

### Falls Windows warnt („Der Computer wurde durch Windows geschützt“)

Der Installer ist (noch) nicht digital signiert. Windows SmartScreen zeigt dann
bei neuen Programmen eine Warnung. Prüfen Sie, dass Sie die Datei von der im
Buch genannten Adresse geladen haben, klicken Sie auf **Weitere Informationen**
und dann auf **Trotzdem ausführen**.

Wer ganz sicher gehen will, vergleicht die Prüfsumme (Wert aus der
`.sha256`-Datei neben dem Download) in PowerShell:

```powershell
Get-FileHash .\TLPerl-Setup-1.0.0-perl5.42.0-tl2026-x64.exe
```

## Installation prüfen

Öffnen Sie ein **neues** PowerShell-Fenster (Startmenü → „PowerShell“) und geben
Sie ein:

```powershell
perl -v
latexmk -v
```

Erwartet: `This is perl 5, version 42 …` bzw. `Latexmk, John Collins, … Version 4.…`.

## Was macht der Installer genau?

* Er kopiert TLPerl nach `%LOCALAPPDATA%\TLPerl` (also z. B.
  `C:\Users\IhrName\AppData\Local\TLPerl`).
* Er fügt den Ordner `…\TLPerl\perl\bin` **am Ende** des PATH Ihres
  Benutzerkontos hinzu. Bestehende Einträge bleiben unverändert.
* Er verändert **nichts** an MiKTeX, VS Code oder anderen Programmen. Ist schon
  ein anderes Perl vorhanden (z. B. Strawberry Perl), bleibt es unangetastet und
  weiterhin vorrangig.

## Aktualisieren

Die neue Version des Installers ausführen. Wenn das Setup zusätzliche Dateien in
`perl` oder `licenses` meldet, diese zuerst außerhalb des Installationsordners
sichern und aus dem Ordner verschieben. Danach das Setup erneut starten.
Bei einer frühen Testversion ohne Dateiliste die bisherige Version nach dem
Sichern über die Windows-Einstellungen deinstallieren.

## Deinstallieren

**Einstellungen → Apps → Installierte Apps → TLPerl → Deinstallieren.**
Entfernt werden nur die Dateien von TLPerl und der vom Installer selbst
hinzugefügte PATH-Eintrag.

## Probleme?

Siehe [TROUBLESHOOTING.md](TROUBLESHOOTING.md).
