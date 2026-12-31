# Lizenzen und Weiterverteilung

> Hinweis: Dies ist eine sorgfältige technische Zusammenstellung, **keine
> Rechtsberatung**.

## Was wird weiterverteilt?

Der Installer enthält ein Perl, das dieses Projekt selbst aus dem unveränderten
offiziellen Quellcode baut, sowie eigene Begleitdateien.

| Bestandteil | Lizenz | Wie erfüllt |
|---|---|---|
| Eigener Code (Skripte, `.iss`, Doku, Tests) | MIT (`LICENSE`) | Lizenztext im Repository und als `licenses/INSTALLER-LICENSE.txt` installiert |
| Perl 5.44.0 (Interpreter, mitgelieferte Module) | GPL ≥ 1 **oder** Artistic License 1.0 | `Artistic`, `Copying` (GPL 1) und der Lizenzabschnitt der Perl-README werden installiert; Copyright-Hinweise in den Moduldateien bleiben erhalten |
| YAML::Tiny, File::HomeDir, File::Which (unverändert von CPAN) | wie Perl | Lizenztexte werden installiert (`licenses/modules/`); Copyright-Hinweise bleiben in den Dateien |
| zlib, bzip2, Unicode-Daten (Teil des Perl-Quellcodes) | zlib-, bzip2-, Unicode-Lizenz | Lizenztexte werden installiert (`licenses/bundled/`) |
| 20 Zeichensatztabellen von Unicode, Inc. (in Encode einkompiliert) | eigene, ältere Hinweise in den Tabellendateien | Hinweise werden im Wortlaut und je Tabelle installiert (`licenses/bundled/Unicode-mappings-NOTICE.txt`) |
| GCC-Laufzeit (libgcc, libstdc++), statisch eingebunden | GPL 3 mit GCC Runtime Library Exception 3.1 | Die Ausnahme erlaubt die Weitergabe von Programmen, die mit GCC regulär kompiliert wurden, unter beliebigen Bedingungen. Texte werden installiert (`licenses/compiler/`) |
| MinGW-w64-Laufzeit und winpthreads, statisch eingebunden | mehrere freizügige Lizenzen (BSD-/MIT-artig, siehe Texte) | Copyright-Hinweise werden installiert (`licenses/compiler/`) |

**Microsoft-DLLs werden nicht weiterverteilt.** Das Perl verwendet nur DLLs, die
zu Windows 10/11 gehören. Jeder Build prüft das (`scripts/lib/check-imports.pl`).

**Für das Gesamtpaket gibt es keine einheitliche Lizenz.** Formulierungen wie
„Perl4LaTeX ist MIT-lizenziert“ ohne diesen Zusatz sind zu vermeiden.

## Perl unter der Artistic License

Entscheidung (30.12.2026): Dieses Projekt gibt Perl unter der **Artistic
License 1.0** weiter. Zusätzlich soll jedem GitHub-Release das unveränderte Quellarchiv
als eigene Datei beiliegen (Entscheidung vom 31.12.2026); der Installer enthält es nicht.
Die CI ist dafür eingerichtet. **Noch zu prüfen:** ob der erste tatsächliche
Release-Entwurf das Archiv enthält und der Tag öffentlich abrufbar ist
(`MAINTENANCE.md`, Abschnitt 10).

* § 4a erlaubt die Weitergabe als Programmdatei, wenn die Standardversion
  verteilt und angegeben wird, wo sie erhältlich ist. Der C- und Perl-Quellcode
  wird **unverändert** kompiliert. `THIRD-PARTY-NOTICES.md` und die installierte
  `README.txt` nennen URL und SHA-256 des Quellcodes auf CPAN.
* Zwei beim Bau erzeugte Dateien (`Config.pm`, `Config_heavy.pl`) werden angepasst,
  damit Perl in jedem Ordner läuft. Dokumentation und Entwicklerdateien sind
  weggelassen. Nach § 3 sind solche Änderungen zu kennzeichnen und öffentlich
  zugänglich zu machen: Beide Dateien enthalten einen Hinweis, das Skript
  `scripts/lib/relocate-config.pl` liegt im öffentlichen Repository, und
  `THIRD-PARTY-NOTICES.md` beschreibt alle Abweichungen.
* **Auslegungsfrage:** Ob ein so angepasstes Paket noch ganz als „Standard
  Version“ gilt, sagt die Lizenz nicht ausdrücklich. TeX Live passt dieselben
  zwei Dateien an. Um den Zweifel auszuräumen, hängt die CI das
  unveränderte Quellarchiv (`perl-….tar.gz`, 21 MB) an das Release an; zusammen mit den
  öffentlichen Skripten ist damit auch § 4b abgedeckt.

## Zeichensatztabellen in Encode

Das Modul Encode enthält Zeichensatztabellen aus `cpan/Encode/ucm` in kompilierter Form.
20 dieser Dateien tragen eigene Copyright-Hinweise von Unicode, Inc. (1991 bis 2011),
deren Wortlaut vom allgemeinen Unicode-Lizenztext abweicht. Sie erlauben die Nutzung und
Kopien, solange der Hinweis dabeibleibt. Ob diese Bedingung auch für die kompilierte Form
gilt, ist eine Auslegungsfrage; die Hinweise liegen deshalb vorsorglich bei. Die übrigen
Tabellen haben im Dateikopf keinen Copyright-Hinweis (geprüft an Perl 5.44.0).

## Inno Setup

Inno Setup ist ein Werkzeug; der erzeugte Installer enthält nur die
Inno-Setup-Laufzeit. Lizenz: „Permission is granted to anyone to use this
software for any purpose, including commercial applications“ (Copyright-Hinweise
dürfen nicht entfernt werden). Die Hersteller **bitten** kommerzielle Nutzer,
eine Lizenz zu kaufen (laut FAQ „not strictly required“). Das Projekt ist
kostenlos und nicht gewinnorientiert; die Bitte betrifft es daher nicht.

## Warum nicht mehr TLPerl aus TeX Live?

Bis zum 30.12.2026 sollte der Installer TLPerl aus TeX Live weiterverteilen.
TLPerl ist mit Visual Studio gebaut und enthält `vcruntime140.dll` und
`vcruntime140_1.dll` von Microsoft. Diese DLLs dürfen nur
[lizenzierte Visual-Studio-Nutzer](https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files?view=msvc-170)
und deren Distributoren weitergeben. Eine Anfrage auf der Liste `tex-live@tug.org`
im Dezember 2026 ergab: TeX Live hat gegen die Weitergabe nichts einzuwenden, die
Rechte an den Microsoft-DLLs ließen sich dort aber nicht sicher klären. Deshalb
baut dieses Projekt Perl selbst mit GCC/MinGW-w64. Damit entfallen die Microsoft-DLLs,
die TeX-Live-Bestandteile und auch der Name TLPerl.

## Offene Fragen

Keine, die ein Release verhindern. Die Auslegungsfrage zur „Standard Version“
steht oben.
