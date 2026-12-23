# Testbericht

**Stand:** 23.12.2026 · Installer `TLPerl-Setup-1.0.0-perl5.42.0-tl2026-x64.exe`
(lokaler Build vor dem Review: SHA-256 `04b832b5a9e18cca1430e9f7cea1baae6c789dec2c9060aa9b2ab5c37669942f`;
CI-Build: siehe Abschnitt 2a. Builds sind nicht bitgenau reproduzierbar.)

> **Freigabestatus: NOCH NICHT produktionsreif freigegeben.** Alle automatisierten
> Tests sind lokal und in der CI bestanden, auch für den Stand nach dem Review
> (nächster Abschnitt). Es fehlen noch die manuellen
> Prüfungen der grafischen Oberfläche und der Integration mit VS Code/LaTeX
> Workshop sowie ein Test in einer *sauberen* Umgebung (frisch installiertes
> Windows mit frisch installiertem MiKTeX), siehe Abschnitt 3.

## Review vom 23.12.2026

Auf Windows 10 Pro 22H2 mit Windows PowerShell 5.1, MiKTeX 26.5 und Latexmk
4.88 bestand der neue Installer **43 von 43 Tests**, ohne übersprungene Fälle.
Der lokale Bericht heißt `test-report-20261223-071359.md`. SHA-256 der getesteten
EXE: `6b542e4667e9e8fd5db6272d6301f2116bd8c6d2578e3efb9473e50e63c0077f`.

* Das Setup verweigerte einen fremden Zielordner auch mit kopiertem Markernamen
  sowie die Neuinstallation über ein zusätzliches Perl-Modul. Das Modul blieb
  erhalten. Das Upgrade von der mit neuer Dateiliste gebauten Testversion
  0.9.0 (Perl 5.40.1) auf 1.0.0 (Perl 5.42.0) gelang.
* Geprüft wurden die Suchreihenfolge mit einer zweiten Perl-Kopie vor und nach
  TLPerl, der Erhalt eines wörtlichen PATH-Werts vom Typ REG_SZ und eines später
  ergänzten gleichwertigen Eintrags. Ein erzwungener Selbsttestfehler lieferte
  Exitcode 10. Der Benutzer-PATH war am Ende exakt wiederhergestellt.
* Das Fetch-Skript verweigerte ein belegtes, unmarkiertes Staging-Ziel.
  Alle sieben MiKTeX-/Latexmk-Tests bestanden.
* Separater Offline-Lauf mit archivierten Signaturdateien: Der festgelegte
  2026-Schnappschuss bestand den Vergleich mit der signierten Referenz. Bei
  falschem Fingerabdruck brach `-CheckOnly` vor dem Entpacken der Referenz ab.
  Ein abweichender Kandidat ohne direkte Signatur wurde vor dem Entpacken abgewiesen.

### Nacharbeit zum Review (Commit `46b9bbf`)

Eine zweite Durchsicht fand drei Mängel, die behoben sind: Nach einem abgebrochenen
Upgrade verweigerte das Setup jeden weiteren Versuch, die Meldung bei zusätzlichen
Dateien nannte die Datei nicht, und nach einem fehlgeschlagenen Selbsttest fehlte
der Hinweis, das Setup erneut auszuführen. Neue Tests: U4 (Setup bei fehlendem Ordner
`perl`), F8 (Staging-Ordner in anderer Groß-/Kleinschreibung). U1 prüft zusätzlich,
dass die Meldung die Datei nennt und dass veraltete Dateien entfernt werden.

| Lauf (23.12.2026) | Ergebnis |
|---|---|
| CI [51289209426](https://github.com/terben/tlperl-installer/actions/runs/51289209426), Windows Server 2025, MiKTeX 26.5, Latexmk 4.90, echtes Strawberry Perl | **45 bestanden, 0 fehlgeschlagen, 0 übersprungen** |
| Lokal, Windows 10 22H2 ohne Adminrechte, MiKTeX 26.5, Latexmk 4.88, Testordner mit Umlauten, mit Upgrade von 0.9.0; Suiten einzeln gestartet (4 + 9 + 32) | **45 bestanden, 0 fehlgeschlagen, 0 übersprungen** |
| Lokal, Standardordner `%LOCALAPPDATA%\TLPerl`, nur Suite Install | **31 bestanden, 0 fehlgeschlagen, 1 übersprungen** (U3, im Lauf darüber abgedeckt) |

SHA-256 der getesteten Installer: lokal
`a95c103a0a736b077aab7f24783724016bf2f63077d0f863854419a6b3c337b3`, CI
`926332af8e03cd3b0ceb55dccb6359cc888786e23a36f2d969ed1463465a21de`.

Die Meldungstexte wurden nur im Protokoll stiller Läufe geprüft. Die manuelle
GUI-Prüfung, der Speichervorgang in VS Code und die saubere Windows-VM sind offen.
Die Abschnitte 2 und 2a beschreiben die Läufe vor dem Review.

## 1. Testumgebung (tatsächlich ausgeführt)

| | |
|---|---|
| System | Windows 10 Pro 22H2 (10.0.19045), x64, Systemcodepage 1252 |
| Benutzerrechte | Standardbenutzer-Token (mittlere Integritätsstufe), **ohne** Adminrechte |
| PowerShell | Windows PowerShell 5.1.19041 |
| MiKTeX | 26.5, benutzerbezogen installiert, automatische Paketinstallation an |
| Latexmk | 4.88 (aus MiKTeX) |
| Perl vorher | keins im PATH (MiKTeX: „could not find the script engine 'perl'“) |
| Inno Setup | 7.1.1 |
| Besonderheit | Entwicklungsrechner, **keine** frische Umgebung; VS Code + LaTeX Workshop installiert |

## 2. Automatisierte Tests (`scripts\test.ps1`) – ausgeführt

Lauf A: Installation in `…\Testordner mit Leerzeichen äöü ß\TLPerl`, mit
Upgrade von 0.9.0 (Perl 5.40.1, TL 2025) → **39 bestanden, 0 fehlgeschlagen**.
Zuletzt am 23.12.2026 zweimal wiederholt, nach den Korrekturen aus der CI
(Abschnitt 2a): jeweils 39/39.
Lauf B: Installation in den Standardordner `%LOCALAPPDATA%\TLPerl` →
**27 bestanden, 0 fehlgeschlagen, 1 übersprungen** (U3: kein älterer Installer übergeben, in Lauf A abgedeckt).
Lauf B stammt vom 22.12.2026, also vor den Korrekturen aus Abschnitt 2a.

| ID | Testfall | Erwartet | Ergebnis |
|---|---|---|---|
| S1–S4 | Konfiguration, Skript-Syntax, Kodierung (BOM), Lizenzdateien, `.gitignore` | gültig | bestanden |
| F1 | Archiv mit 1 verändertem Byte | Abbruch „SHA-256 stimmt nicht“ | bestanden |
| F2 | abgeschnittenes Archiv | Abbruch „falsche Größe“ | bestanden |
| F3 | Archiv ohne `perl542.dll`, aber passende Prüfsumme | Abbruch „Unerwartete Dateianzahl“ | bestanden |
| F4 | wie F3, ohne Dateianzahl-Prüfung | Abbruch (perl.exe startet nicht) | bestanden |
| F5 | Archiv mit `../`-Pfad (Zip-Slip) | Abbruch, keine Datei außerhalb geschrieben | bestanden |
| F6 | falsche erwartete Perl-Version | Abbruch | bestanden |
| F7 | erste Download-Quelle liefert falsche Datei | verworfen, zweite Quelle genutzt | bestanden |
| I1 | Zielordner mit `Ω α 中文` | Installation verweigert, nichts installiert | bestanden |
| I2 | Zielordner mit fremden Dateien | verweigert, fremde Datei unberührt | bestanden |
| I3 | Zielordner mit `;` | verweigert | bestanden |
| I4 | stille Installation ohne Adminrechte | Exit 0, Eintrag nur unter HKCU, Selbsttest ok | bestanden |
| I5 | installierte Dateien = Build | identische Dateiliste + SHA-256 | bestanden |
| I6 | Benutzer-PATH | alter Wert zeichengenau + `;…\perl\bin`, Typ REG_EXPAND_SZ, `%USERPROFILE%` unexpandiert | bestanden |
| I7 | Erkennung anderer Perl-Installationen | im Log protokolliert | bestanden |
| I8 | `perl -v` in neuem Prozess | v5.42.0 aus TLPerl | bestanden |
| I9 | Latexmk-Module | alle 20 ladbar | bestanden |
| L1 | `latexmk -v` (MiKTeX findet Perl über Benutzer-PATH) | Exit 0 | bestanden |
| L2 | Latexmk nutzt wirklich TLPerl (`$^X`) | TLPerl-Pfad | bestanden |
| L3 | LuaLaTeX, einfaches Dokument, `-outdir=build` | PDF nur in `build\` | bestanden |
| L4 | Inhaltsverzeichnis + Querverweise | keine undefinierten Referenzen | bestanden |
| L5 | biblatex + Biber (Umlaute in .bib) | .bbl, Zitate aufgelöst | bestanden |
| L6 | Standardrezept von LaTeX Workshop (`-synctex=1 … -pdf -outdir=out`) | PDF + SyncTeX | bestanden |
| L7 | Dateiname `Übung mit Leerzeichen.tex` in Ordner mit Umlauten | PDF | bestanden |
| U1/U2 | erneute Installation (mit simulierten Altdateien) | keine Duplikate im PATH, Altdateien entfernt, Dateien = Build | bestanden |
| U3 | Upgrade 0.9.0 (Perl 5.40.1) → 1.0.0 (Perl 5.42.0) | ein Eintrag, gleicher Ordner, keine `perl540.dll` usw. | bestanden |
| P1 | anderes Perl (simuliert) vorrangig im PATH | erkannt, nicht verändert, bleibt vorrangig | bestanden |
| D1–D4 | Deinstallation | Einträge weg, nur eigene Dateien gelöscht (Benutzerdatei bleibt), PATH zeichengenau wie vorher, anderes Perl unverändert | bestanden |
| D5 | PATH-Eintrag war vorher manuell da | bleibt erhalten | bestanden |
| D6 | PATH endet auf `;` | exakt wiederhergestellt | bestanden |
| D7 | kein Benutzer-PATH vorhanden | angelegt und wieder entfernt | bestanden |
| Z1 | Ursprünglicher PATH nach den Tests | identisch | bestanden |

Zusätzlich manuell ausgeführt und bestanden:
* `update-upstream.ps1` reproduziert alle Werte in `config\upstream.json`
  unabhängig (inkl. GPG-Prüfung, dateiweiser Vergleich von 2002 Dateien).
* `update-upstream.ps1 -CheckOnly` (meldet korrekt „keine neue Version“).
* Direkte Signaturprüfung für `tlnet-final/2025` gültig; eine manipulierte
  `.sha512` wird von `gpgv` mit BADSIG abgelehnt.
* `install-build-tools.ps1`: Inno Setup ohne Adminrechte installiert, Hash und
  Authenticode geprüft.
* Nach allen Testläufen: Benutzer-PATH zeichengenau identisch mit der Sicherung
  vor Testbeginn; keine Registry- oder Dateireste.

Während der Entwicklung gefundene und behobene Fehler (Auszug): fehlendes
`amsmath` im Testdokument; Codepage-Fehler beim Auslesen von `$^X` im Test;
`README.TEXLIVE` fehlt in TL 2025 (jetzt optional); Skalar statt Array bei einer
einzelnen URL in `update-upstream.ps1`; verworfene Download-Quellen wurden
nicht gemeldet.

## 2a. GitHub Actions (CI) – ausgeführt

Lauf [51205236629](https://github.com/terben/tlperl-installer/actions/runs/51205236629)
am 23.12.2026 auf Commit `54f105a` (nach dem Umschreiben der Historie inhaltsgleich `9904c9b`), manuell gestartet:
**39 bestanden, 0 fehlgeschlagen, 0 übersprungen** (Dauer knapp 10 Minuten).

| | |
|---|---|
| System | Windows Server 2025 Datacenter (10.0.26100), x64, Codepage 1252, Runner `windows-2025` |
| Benutzerrechte | Administrator (Runner-Vorgabe), deshalb ist I4 „ohne Adminrechte“ hier nur eingeschränkt aussagekräftig; siehe lokaler Lauf |
| PowerShell | Windows PowerShell 5.1.26100 |
| MiKTeX | Setup 25.12 (SHA-256 geprüft), frisch installiert und auf 26.5 aktualisiert |
| Latexmk | **4.90** (lokal: 4.88). Alle LaTeX-Tests bestanden |
| Perl vorher | keins im PATH. Das vorinstallierte Strawberry Perl wurde aus dem System-PATH entfernt und in P1 als **echtes** anderes Perl verwendet |
| Inno Setup | 7.1.1 (festgelegte Version, beim Kompilieren geprüft) |
| Installer-SHA-256 (CI-Build) | `3c7427ac0a700aeb9eeb3f42bb68690abb34860d7cf776eb333a07c6578d9bd6` |

Die ersten drei CI-Läufe am 22.12.2026 scheiterten. Die gefundenen Fehler
sind behoben, kein Test wurde abgeschwächt:

1. Mehrere `curl.exe` im PATH des Runners → Pfad ungültig. Jetzt wird der erste Treffer verwendet.
2. Das MiKTeX-Setup ist nicht Authenticode-signiert. Geprüft wird jetzt die auf miktex.org veröffentlichte SHA-256 (`tests/ci/miktex.json`).
3. Dritter Lauf, abgebrochen nach dem Zeitlimit von 120 Minuten:
   * Es wurde mit dem vorinstallierten **Inno Setup 6.7.1** gebaut statt mit 7.1.1. Der Build erzwingt jetzt die festgelegte Version.
   * Die Fehlermeldung bei ungeeignetem Ordner wartete trotz `/SUPPRESSMSGBOXES` auf „OK“ (I1 hing). Sie verwendet jetzt `SuppressibleMsgBox`. Außerdem hat der Test ein Zeitlimit je Setup-Aufruf.
   * F4: `perl.exe` aus einem Archiv ohne `perl542.dll` lud über den PATH die DLL von Strawberry Perl. Jetzt wird die DLL vor dem Start geprüft, und Perl startet mit eingeschränktem PATH.
   * F7: Windows PowerShell bricht die Ausgabe nach 120 Zeichen um. Die Meldungsprüfung ignoriert jetzt Zeilenumbrüche.

## 3. Noch NICHT ausgeführt – vor der Freigabe manuell erledigen

| Test | Warum offen | Wie |
|---|---|---|
| Grafische Oberfläche (Doppelklick, Sprache DE/EN, Ordnerseite, Hinweistext zu anderem Perl, Erfolgsmeldung, Fehlermeldungen bei ungeeignetem Ordner) | Alle automatischen Tests laufen still (`/VERYSILENT`) | `MAINTENANCE.md`, Abschnitt 9 |
| VS Code + LaTeX Workshop: Speichern → PDF | GUI nicht automatisierbar; nur das LaTeX-Workshop-Kommando wurde nachgestellt (L6) | dito |
| Saubere Umgebung (Windows-Sandbox/VM ohne Perl, MiKTeX frisch installiert) | Entwicklungsrechner ist nicht „sauber“ | dito |
| Deinstallation über „Einstellungen → Apps“ (GUI) | still über `unins000.exe` getestet | dito |
| Release-Job der CI (Tag `v…` → Release-Entwurf) | wird erst beim ersten Tag ausgeführt | beim Release prüfen |
| Windows 11, ARM64 | nicht verfügbar | Sandbox/VM |
| Systemweit installiertes MiKTeX (`C:\Program Files\MiKTeX`) | nicht verfügbar | VM |
| Signierter Installer | kein Zertifikat | `MAINTENANCE.md`, Abschnitt 14 |

## 4. Bekannte Einschränkungen

* TLPerl funktioniert nur in Pfaden, die in der Windows-ANSI-Codepage darstellbar
  sind; der Installer verhindert ungeeignete Pfade (Benutzer muss z. B.
  `C:\TLPerl` wählen).
* Ein vorhandenes anderes Perl im PATH behält Vorrang (gewollt).
* Der Ordner `perl\bin` (inkl. `vcruntime140*.dll`) liegt im Benutzer-PATH
  (wie bei Strawberry Perl üblich).
* Die Installer-`.exe` ist nicht bitgenau reproduzierbar (Zeitstempel).
* TLPerl ist upstream „not intended for general use“; TeX Live garantiert die
  Eignung für Latexmk nicht.
