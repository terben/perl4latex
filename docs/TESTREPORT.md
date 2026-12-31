# Testbericht

**Stand:** 31.12.2026 · Installer `Perl4LaTeX-Setup-1.0.0-perl5.44.0-x64.exe`
(lokaler Build, SHA-256 `4fd55cd6a6719e7c1fdd182b7f81791c00ff5271a279de4d6e2bc2f3a6352cda`;
Builds sind nicht bitgenau reproduzierbar)

> **Freigabestatus: NOCH NICHT produktionsreif freigegeben.** Alle automatisierten
> Tests sind lokal bestanden. Es fehlen die manuellen Prüfungen der grafischen
> Oberfläche und der Integration mit VS Code/LaTeX Workshop, ein Test in einer
> *sauberen* Umgebung und ein Lauf der CI mit dem neuen Build, siehe Abschnitt 4.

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
| Suiten Static und Stage | **14 bestanden, 0 fehlgeschlagen** |
| Suite Install, Testordner mit Leerzeichen und Umlauten, mit Upgrade von 0.9.0 (Perl 5.42.3) | **34 bestanden, 0 fehlgeschlagen, 0 übersprungen** |
| Suite Install, Standardordner `%LOCALAPPDATA%\Perl4LaTeX` | **33 bestanden, 0 fehlgeschlagen, 1 übersprungen** (U3, im Lauf darüber abgedeckt) |

| ID | Testfall | Erwartet | Ergebnis |
|---|---|---|---|
| S1–S4 | Konfiguration, Skript-Syntax, Kodierung (BOM), Lizenzdateien, `.gitignore` | gültig | bestanden |
| F1 | Quellcode mit 1 verändertem Byte | Abbruch „falsche SHA-256“ | bestanden |
| F2 | abgeschnittener Quellcode | Abbruch „falsche Groesse“ | bestanden |
| F3, F4 | Paket ohne Perl-DLL (ohne/mit passender Dateiliste) | Abbruch, Datei wird genannt | bestanden |
| F5 | nachträglich veränderte Datei im Paket | Abbruch, Datei wird genannt | bestanden |
| F6 | falsche erwartete Perl-Version | Abbruch | bestanden |
| F7 | erste Download-Quelle liefert falsche Datei | verworfen, zweite Quelle genutzt | bestanden |
| F9 | Modul benötigt eine DLL, die nicht zu Windows gehört | Abbruch, DLL wird genannt | bestanden |
| F0 | belegter fremder Staging-Ordner | verweigert, Datei bleibt | bestanden |
| F8 | eigener Staging-Ordner | wiederverwendet, keine schreibgeschützten Dateien | bestanden |
| I1–I3 | Zielordner mit `Ω α 中文`, mit fremden Dateien, mit `;` | verweigert, nichts verändert | bestanden |
| I4 | stille Installation ohne Adminrechte | Exit 0, Eintrag nur unter HKCU | bestanden |
| I5 | installierte Dateien = Build | identische Dateiliste + SHA-256 | bestanden |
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
| P1, P2 | anderes Perl (simuliert) vor bzw. hinter Perl4LaTeX im PATH | erkannt, unverändert, Vorrang richtig gemeldet | bestanden |
| D1–D4 | Deinstallation | nur Eigenes entfernt, PATH zeichengenau wie vorher | bestanden |
| D5–D8 | Sonderfälle des PATH (Eintrag schon vorhanden, `;` am Ende, kein PATH, REG_SZ) | exakt erhalten bzw. wiederhergestellt | bestanden |
| D9 | erzwungener Fehler im Selbsttest | Exitcode 10, PATH bleibt erhalten | bestanden |
| Z1 | ursprünglicher PATH nach den Tests | identisch | bestanden |

Zusätzlich unabhängig vom Testskript geprüft: Der Benutzer-PATH war danach identisch
mit einer vorher angelegten Kopie; Installationsordner, Registry-Schlüssel und
Deinstallationseintrag waren entfernt. `update-upstream.ps1 -CheckOnly` meldet richtig
„Perl ist aktuell“; mit `-Compiler -Write` erzeugt es dieselben Werte, die festgelegt sind.

Beim Umbau gefundener und behobener Fehler: Perl installiert seine Dateien
schreibgeschützt (Tests F5 und F9 schlugen deshalb fehl). `stage-perl.ps1` hebt den
Schreibschutz auf, F8 prüft es.

## 4. Noch NICHT ausgeführt

| Test | Warum offen | Wie |
|---|---|---|
| Grafische Oberfläche (Doppelklick, Sprache DE/EN, Ordnerseite, Hinweistext zu anderem Perl, Erfolgsmeldung, Fehlermeldungen) | Alle automatischen Tests laufen still (`/VERYSILENT`) | `MAINTENANCE.md`, Abschnitt 9 |
| VS Code + LaTeX Workshop: Speichern → PDF | GUI nicht automatisierbar; nur das Kommando wurde nachgestellt (L6) | dito |
| Saubere Umgebung (Windows-Sandbox/VM ohne Perl, MiKTeX frisch installiert) | Entwicklungsrechner ist nicht „sauber“ | dito |
| Deinstallation über „Einstellungen → Apps“ (GUI) | nur still getestet | dito |
| CI mit dem neuen Build, darin echtes Strawberry Perl | wird erst mit dem öffentlichen Repository gestartet | `MAINTENANCE.md`, Abschnitt 13 |
| Release-Job der CI (Tag → Release-Entwurf) | wird erst beim ersten Tag ausgeführt | beim Release prüfen |
| Windows 11, ARM64, systemweit installiertes MiKTeX | nicht verfügbar | Sandbox/VM |
| Signierter Installer | kein Zertifikat | `MAINTENANCE.md`, Abschnitt 14 |

## 5. Bekannte Einschränkungen

* Perl4LaTeX funktioniert nur in Pfaden, die in der Windows-ANSI-Codepage darstellbar
  sind; der Installer verhindert ungeeignete Pfade (dann z. B. `C:\Perl4LaTeX` wählen).
* Ein vorhandenes anderes Perl im PATH behält Vorrang (gewollt).
* Außer den Perl-eigenen Modulen sind nur die für `latexindent` nötigen enthalten. Andere
  Skripte, die weitere CPAN-Module brauchen, funktionieren nicht.
* Die Installer-`.exe` ist nicht bitgenau reproduzierbar (Zeitstempel).
