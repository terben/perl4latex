# Testbericht

**Stand:** 31.12.2026 · Installer `Perl4LaTeX-Setup-1.0.0-perl5.44.0-x64.exe`
(lokaler Build, SHA-256 `7fd007ace4051b685b3ce8ca77b6e2262d861021f47b6a6260fecc27a65a9def`;
Builds sind nicht bitgenau reproduzierbar)

> **Freigabestatus: freigegeben für Version 1.0.0.** Alle automatisierten Tests sind lokal und
> in der CI auf einem frischen Windows ohne Perl im PATH bestanden, ebenso die manuellen Tests
> von Oberfläche und VS Code (Abschnitt 4). Nicht geprüfte Punkte stehen in Abschnitt 5.

Berichte über das frühere Paket mit TLPerl aus TeX Live stehen in der Git-Historie
(`git show 1815a47:docs/TESTREPORT.md`). Sie gelten für diesen Installer nicht.

## 1. Testumgebung

| | |
|---|---|
| System | Windows 10 Pro 22H2 (10.0.19045), x64, Systemcodepage 1252 |
| Benutzerrechte | Standardbenutzer-Token, **ohne** Adminrechte |
| PowerShell | Windows PowerShell 5.1 |
| MiKTeX / Latexmk | 26.5, benutzerbezogen installiert / 4.88 |
| Perl vorher | keins im PATH |
| Compiler / Inno Setup | WinLibs GCC 16.2.0 (UCRT, r3) / 7.1.1 |
| Besonderheit | Entwicklungsrechner, **keine** frische Umgebung |

## 2. Perls eigene Testsuite

Perl 5.44.0 wurde mit demselben Compiler und denselben Einstellungen, die auch
`build-perl.ps1` verwendet, gebaut und vollständig getestet:

**Files=2945, Tests=1389944, Result: PASS**, Laufzeit 27 Minuten. Perl überspringt
dabei selbst einige Tests, die es unter Windows nicht gibt (z. B. `getpwuid`).

Dieser Lauf fand in einem Probebau statt. Ein zweiter Lauf am selben Tag über
`build-perl.ps1 -RunPerlTests` (eigener Arbeitsordner) war ebenfalls vollständig erfolgreich.

## 3. Automatisierte Tests (`scripts\test.ps1`)

| Lauf | Ergebnis |
|---|---|
| Freigabelauf (`-Release`): alle Suiten, Testordner mit Leerzeichen und Umlauten, Upgrade von 0.9.0 (Perl 5.42.3), Perl von Git für Windows als anderes Perl | **55 bestanden, 0 fehlgeschlagen, 0 übersprungen** |
| Suite Install im Standardordner `%LOCALAPPDATA%\Perl4LaTeX` | **34 bestanden, 0 fehlgeschlagen, 1 übersprungen** (U3, kein älterer Installer angegeben) |
| CI, [Lauf 53041034474](https://github.com/terben/perl4latex/actions/runs/53041034474), Commit `384fb42`, Freigabelauf mit echtem Strawberry Perl | **55 bestanden, 0 fehlgeschlagen, 0 übersprungen** |
| Release-Lauf für den Tag `v1.0.0`, [Lauf 53044242178](https://github.com/terben/perl4latex/actions/runs/53044242178), Commit `7de8ac7` | **55 bestanden, 0 fehlgeschlagen, 0 übersprungen** |

Der Release-Lauf hat den veröffentlichten Installer gebaut und getestet (SHA-256
`b9f79aea488a86e036e87ad11aba413fa57d481880d0968c1206e54ee32a1166`). Der öffentliche Download
hat dieselbe Prüfsumme.

Umgebung der CI: Windows Server 2025 (10.0.26100), kein Perl im PATH, MiKTeX 26.5 frisch
installiert, Latexmk 4.90, Strawberry Perl 5.42.0 als anderes Perl, Prozess **mit**
Adminrechten. Der Nachweis ohne Adminrechte stammt aus den lokalen Läufen.

| ID | Testfall | Erwartet | Ergebnis |
|---|---|---|---|
| S1–S5 | Konfiguration, Skript-Syntax, Kodierung (BOM), Lizenzdateien, `.gitignore`, Pfadvergleich an Ordnergrenzen | gültig | bestanden |
| F1 | Quellcode mit 1 verändertem Byte | Abbruch „falsche SHA-256“ | bestanden |
| F2 | abgeschnittener Quellcode | Abbruch „falsche Groesse“ | bestanden |
| F3, F4 | Paket ohne Perl-DLL (ohne/mit passender Dateiliste) | Abbruch, Datei wird genannt | bestanden |
| F5 | nachträglich veränderte Datei im Paket | Abbruch, Datei wird genannt | bestanden |
| F6 | falsche erwartete Perl-Version | Abbruch | bestanden |
| F7 | erste Download-Quelle liefert falsche Datei | verworfen, zweite Quelle genutzt | bestanden |
| F9 | Modul benötigt eine DLL, die nicht zu Windows gehört | Abbruch, DLL wird genannt | bestanden |
| F10 | Modul benötigt die DLL einer anderen Perl-Version | Abbruch, DLL wird genannt | bestanden |
| F11 | Inno Setup scheitert beim erneuten Build | Abbruch, vorhandener Installer und Prüfsumme bleiben | bestanden |
| F12 | Signatur mit nicht vertrauenswürdigem Zertifikat | Abbruch, vorhandener Installer bleibt | bestanden |
| F0 | belegter fremder Staging-Ordner | verweigert, Datei bleibt | bestanden |
| F8 | eigener Staging-Ordner | wiederverwendet, keine schreibgeschützten Dateien | bestanden |
| R1 | kein Perl im System- und Benutzer-PATH vor der Installation | keins | bestanden |
| I1–I3 | Zielordner mit `Ω α 中文`, mit fremden Dateien, mit `;` | verweigert, nichts verändert | bestanden |
| I4 | stille Installation ohne Adminrechte | Exit 0, Eintrag nur unter HKCU | bestanden |
| I5 | installierte Dateien = Build, einschließlich README, JSON und `installed-files.txt` | identische Dateiliste + SHA-256; Liste nennt genau die installierten Dateien und Ordner | bestanden |
| I6 | Benutzer-PATH | alter Wert zeichengenau + eigener Eintrag | bestanden |
| I7 | Erkennung anderer Perl-Installationen | im Log protokolliert | bestanden |
| I8 | `perl -v` in neuem Prozess | v5.44.0 aus Perl4LaTeX | bestanden |
| I9 | Latexmk-Module | alle 23 ladbar | bestanden |
| I10 | Perl-Konfiguration nennt den tatsächlichen Ordner | Installationsordner | bestanden |
| L1, L2 | MiKTeX findet Perl über den Benutzer-PATH, Latexmk nutzt Perl4LaTeX | Exit 0, richtiger Pfad | bestanden |
| L3 | LuaLaTeX, einfaches Dokument, separates Build-Verzeichnis | PDF nur in `build\` | bestanden |
| L4 | Inhaltsverzeichnis + Querverweise | keine undefinierten Referenzen | bestanden |
| L5 | biblatex + Biber (Umlaute in .bib) | Zitate aufgelöst | bestanden |
| L6 | Standardrezept von LaTeX Workshop | PDF + SyncTeX | bestanden |
| L7 | Dateiname mit Umlaut und Leerzeichen | PDF | bestanden |
| L8 | `latexindent` formatiert ein Dokument mit Umlauten | eingerückt, Umlaute erhalten | bestanden |
| U1, U2 | erneute Installation mit simulierten Altdateien und fremdem Modul | keine Duplikate, Altdateien entfernt, fremde Datei genannt | bestanden |
| U3 | Upgrade 0.9.0 (Perl 5.42.3) → 1.0.0 (Perl 5.44.0) | ein Eintrag, keine Altdateien | bestanden |
| U4 | Setup nach abgebrochenem Upgrade | Exit 0, Dateien = Build | bestanden |
| P1, P2 | anderes Perl (echt: Git für Windows, Perl 5.42.2, in der CI Strawberry Perl; im Standardordner-Lauf simuliert) vor bzw. hinter Perl4LaTeX im PATH | erkannt, unverändert, Vorrang richtig gemeldet | bestanden |
| D1–D4 | Deinstallation | nur Eigenes entfernt, PATH zeichengenau wie vorher | bestanden |
| D5–D8 | Sonderfälle des PATH (Eintrag schon vorhanden, `;` am Ende, kein PATH, REG_SZ) | exakt erhalten bzw. wiederhergestellt | bestanden |
| D9 | erzwungener Fehler im Selbsttest | Exitcode 10, PATH bleibt erhalten | bestanden |
| D10 | PATH lässt sich bei der Deinstallation nicht ändern | Fehler im Log, Vermerk bleibt, erneute Deinstallation räumt auf | bestanden |
| Z1 | ursprünglicher PATH nach den Tests | identisch | bestanden |
| R2 | jeder Pflichttest ist gelaufen und bestanden | vollständig | bestanden |

Zusätzlich unabhängig vom Testskript geprüft: Der Benutzer-PATH war danach identisch
mit einer vorher angelegten Kopie; Installationsordner, Registry-Schlüssel und
Deinstallationseintrag waren entfernt. `update-upstream.ps1 -CheckOnly` meldet richtig
„Perl ist aktuell“; mit `-Compiler -Write` erzeugt es dieselben Werte, die festgelegt sind.

Beim Umbau gefundener und behobener Fehler: Perl installiert seine Dateien
schreibgeschützt (Tests F5 und F9 schlugen deshalb fehl). `stage-perl.ps1` hebt den
Schreibschutz auf, F8 prüft es.

Nach dem Review vom 31.12.2026 (Stand `af53503`) wurden Installer und Vergleichsversion mit
frisch entpacktem Compiler neu gebaut und alle Tests wiederholt. Die Compiler-Einstellungen
für Perl sind dabei gleich geblieben, deshalb wurde Perls eigene Testsuite (Abschnitt 2) nicht
erneut ausgeführt. Ein erster Freigabelauf meldete einen Fehler im neuen Test F12: Er erwartete die
Meldung von `build.ps1`, eine ganz fehlende Signatur lehnt aber schon Inno Setup ab. F12
signiert jetzt mit einem nicht vertrauenswürdigen Testzertifikat und prüft damit `build.ps1`.

## 4. Manuelle Tests

Durchgeführt vom Projektbetreiber am 31.12.2026 auf dem Entwicklungsrechner (Abschnitt 1),
VS Code 1.151.1, LaTeX Workshop 10.21.1:

| Schritt | Ergebnis |
|---|---|
| `latexmk` und `perl` in VS Code vor der Installation | schlagen wie erwartet fehl |
| Installation mit dem Installer | erfolgreich |
| VS Code neu gestartet, `latexmk` und `perl` aufgerufen | werden gefunden |
| LaTeX-Datei in VS Code übersetzt | erfolgreich |
| Deinstallation | erfolgreich; danach geprüft: Ordner, Registry-Einträge und PATH-Eintrag entfernt, PATH wie vorher |
| Version 0.9.0 auf Englisch installiert (`/LANG=en`) | erfolgreich |
| Upgrade auf 1.0.0 | erfolgreich |
| Formatieren mit `latexindent` in VS Code | erfolgreich |
| Ungeeigneter Ordner `C:\Test;Ordner` | wird mit Meldung abgelehnt |

## 5. Noch NICHT ausgeführt

| Test | Warum offen | Wie |
|---|---|---|
| Hinweis auf ein anderes Perl im Fenster des Installers | Erkennung automatisch geprüft (P1, P2), Anzeige noch nicht angesehen | `MAINTENANCE.md`, Abschnitt 9.2 |
| Oberfläche und VS Code auf einem frisch installierten Windows, Standardbenutzer | kein zweiter Rechner vorhanden; die CI prüfte dort nur die stille Installation | `MAINTENANCE.md`, Abschnitt 9.2 |
| Windows 11, ARM64, systemweit installiertes MiKTeX | nicht verfügbar | Sandbox/VM |
| Signierter Installer | kein Zertifikat | `MAINTENANCE.md`, Abschnitt 14 |

## 6. Bekannte Einschränkungen

* Perl4LaTeX funktioniert nur in Pfaden, die in der Windows-ANSI-Codepage darstellbar
  sind; der Installer verhindert ungeeignete Pfade (dann z. B. `C:\Perl4LaTeX` wählen).
* Ein vorhandenes anderes Perl im PATH behält Vorrang (gewollt).
* Außer den Perl-eigenen Modulen sind nur die für `latexindent` nötigen enthalten. Andere
  Skripte, die weitere CPAN-Module brauchen, funktionieren nicht.
* Die Installer-`.exe` ist nicht bitgenau reproduzierbar (Zeitstempel).
