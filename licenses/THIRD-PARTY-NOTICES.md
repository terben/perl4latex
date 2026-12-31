# Third-party notices / Hinweise zu Drittkomponenten

Perl4LaTeX enthält Perl 5, vom Perl4LaTeX-Projekt aus dem **unveränderten
offiziellen Quellcode** mit GCC/MinGW-w64 gebaut. Das Installer-Projekt selbst
(Skripte, Inno-Setup-Skript, Dokumentation) steht unter der MIT-Lizenz
(`INSTALLER-LICENSE.txt`). **Diese MIT-Lizenz gilt nicht für die unten genannten
Komponenten.** Für das Gesamtpaket gibt es keine einheitliche Lizenz; jede
Komponente bleibt unter ihren eigenen Bedingungen.

Perl4LaTeX contains Perl 5, built by the Perl4LaTeX project from the **unmodified
official source code** with GCC/MinGW-w64. The installer project itself is MIT
licensed; that license does **not** apply to the components listed below.

| Komponente | Wo enthalten | Lizenz | Lizenztext |
|---|---|---|---|
| Perl-Interpreter und mitgelieferte Module | `perl/bin`, `perl/lib` | Perl-Lizenz: wahlweise GNU GPL Version 1 oder später **oder** Artistic License (1.0). Einzelne Module können abweichende Hinweise in der Moduldatei tragen | `perl/Artistic`, `perl/Copying`, `perl/README-LICENSING.txt` |
| YAML::Tiny 1.78, File::HomeDir 1.006, File::Which 1.27 | `perl/site/lib`, unverändert von CPAN | wie Perl (GPL oder Artistic License) | `modules/*-LICENSE.txt` |
| zlib | einkompiliert in Compress::Raw::Zlib | zlib-Lizenz | `bundled/zlib-LICENSE.txt` |
| bzip2/libbzip2 | einkompiliert in Compress::Raw::Bzip2 | bzip2-Lizenz (BSD-artig) | `bundled/bzip2-LICENSE.txt` |
| Unicode Character Database | `perl/lib/unicore`, Unicode-Tabellen in Perl | Unicode License | `bundled/Unicode-LICENSE.txt` |
| 20 Zeichensatztabellen von Unicode, Inc. (ISO-8859-Reihe, KOI8-R/-U, Adobe Standard/Symbol/Zapf Dingbats) | einkompiliert in Encode (`perl/lib/auto/Encode`) | ältere Unicode-Hinweise von 1991 bis 2011, je Tabelle aufgeführt | `bundled/Unicode-mappings-NOTICE.txt` |
| GCC-Laufzeitbibliotheken (libgcc, libstdc++) | statisch eingebunden | GPL 3 **mit** GCC Runtime Library Exception 3.1 | `compiler/GCC-COPYING3.txt`, `compiler/GCC-COPYING.RUNTIME.txt` |
| MinGW-w64-Laufzeit | statisch eingebunden | mehrere freizügige Lizenzen, siehe Text | `compiler/MinGW-w64-runtime-COPYING.txt` |
| winpthreads (Teil von MinGW-w64) | statisch eingebunden | MIT/BSD | `compiler/winpthreads-COPYING.txt` |

Microsoft-DLLs sind nicht enthalten. Perl verwendet die zu Windows gehörende
C-Laufzeit (Universal C Runtime).

## Quellcode / Source code

* Perl 5.44.0, Standardversion („Standard Version“ im Sinne der Artistic License):
  <https://www.cpan.org/src/5.0/perl-5.44.0.tar.gz>
  (SHA-256 `3b855066b92491cb40e86affb1ca57d1a388aa43e51b91c7806a32c2f65f96c3`)
* Zusatzmodule: <https://metacpan.org/dist/YAML-Tiny>, <https://metacpan.org/dist/File-HomeDir>,
  <https://metacpan.org/dist/File-Which>
* Compiler: WinLibs GCC 16.2.0 mit MinGW-w64 14.0.0 (UCRT), Release r3,
  <https://github.com/brechtsanders/winlibs_mingw/releases>
* Bauanleitung und alle Skripte:
  <https://github.com/terben/perl4latex>, Datei `scripts/build-perl.ps1`. Der Stand zu genau
  dieser Installer-Version steht unter dem Tag, den die installierte `README.txt` nennt.
  Dem Release liegt außerdem das unveränderte Perl-Quellarchiv bei.

## Änderungen gegenüber einer normalen Perl-Installation / Modifications

Der C- und Perl-Quellcode wird unverändert kompiliert. Danach:

* `perl/lib/Config.pm` und `perl/lib/Config_heavy.pl` (beim Bau erzeugte Dateien)
  werden so angepasst, dass Perl in jedem Ordner funktioniert. Die Änderung ist in
  den Dateien vermerkt und in `scripts/lib/relocate-config.pl` nachlesbar.
* Weggelassen sind die Dokumentation (`.pod`-Dateien, siehe
  <https://perldoc.perl.org/>), die Hilfsprogramme in `perl/bin` außer `perl.exe`
  und `wperl.exe` sowie Dateien zum Entwickeln eigener C-Erweiterungen
  (`perl/lib/CORE`, `.a`-Dateien). Alle zu Perl gehörenden Module sind enthalten.
* Hinzugefügt sind die oben genannten drei Zusatzmodule in `perl/site/lib`.
* Der Installer fügt hinzu: `README.txt`, `Perl4LaTeX-Installer.json`,
  `installed-files.txt`, den Ordner `licenses/` und die Deinstallationsdateien
  von Inno Setup.

The C and Perl source code is compiled unmodified. Afterwards `Config.pm` and
`Config_heavy.pl` (generated during the build) are changed to make Perl
relocatable; documentation, helper programs and files for developing C extensions
are omitted. All core modules are included; the three additional modules listed above
were added in `perl/site/lib`.

Dies ist **kein offizielles Produkt** der Perl-Entwickler, von MiKTeX, TeX Live
oder Latexmk. Bei Problemen bitte an das Perl4LaTeX-Projekt wenden.

This is **not** an official product of the Perl developers, MiKTeX, TeX Live or
Latexmk. Please report problems to the Perl4LaTeX project.
