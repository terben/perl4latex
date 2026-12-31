# Recherche: ein kleines Perl für Latexmk und MiKTeX

Stand: 31.12.2026. Alle Aussagen sind, soweit nicht anders vermerkt, durch eigene
Prüfung belegt (Download, Kompilieren, Ausführen).

## 1. Ausgangslage

* Latexmk ist ein Perl-Programm. MiKTeX enthält kein Perl und meldet ohne Perl:
  `MiKTeX could not find the script engine 'perl' which is required to execute 'latexmk'.`
* MiKTeX sucht `perl.exe` über den `PATH`. Es genügt also ein Perl im
  Benutzer-PATH; eine Anpassung von MiKTeX ist nicht nötig.
* Biber ist bei MiKTeX ein eigenständiges Programm und braucht kein Perl.

## 2. Welches Perl?

| Möglichkeit | Bewertung |
|---|---|
| Strawberry Perl | vollständige Entwicklungsumgebung mit Compiler, mehrere hundert MB, für Latexmk unverhältnismäßig |
| TLPerl aus TeX Live | klein und mit Latexmk erfolgreich getestet. Enthält aber zwei Microsoft-DLLs, deren Weitergabe durch dieses Projekt nicht sicher geklärt werden konnte (siehe [LICENSING.md](LICENSING.md)) |
| TLPerl ohne die Microsoft-DLLs | läuft nur, wenn die DLLs zufällig schon auf dem Rechner sind; für Anfänger ungeeignet |
| Cygwin-/MSYS-Perl | andere Pfad-Schreibweise (`/cygdrive/c/…`), braucht `cygwin1.dll`; für die Zusammenarbeit mit MiKTeX ungeeignet |
| **Eigener Build mit GCC/MinGW-w64** | klein, keine fremden DLLs, vollständig aus festgelegten Quellen, Lizenzen klar. **Gewählt.** |

## 3. Quellcode und Compiler

* Perl 5.44.0, neueste stabile Version am 31.12.2026. Stabile Versionen haben eine
  gerade zweite Zahl. Offizieller Bezug: <https://www.cpan.org/src/5.0/>.
* Integrität: Die SHA-256 stimmt zwischen `www.cpan.org` und der metaCPAN-API
  überein. Das ist **keine** Signaturprüfung.
* Compiler: [WinLibs](https://winlibs.com/), eine fertige Zusammenstellung von GCC
  und MinGW-w64 als ZIP. Sie muss nicht installiert werden. Verwendet wird die
  Variante für 64 Bit mit UCRT, SEH und POSIX-Threads, ohne LLVM.
* Alle Werte stehen in `config/upstream.json`.

## 4. Wie wird gebaut?

Perls Quellcode enthält ein Makefile für Windows und GCC (`win32/GNUmakefile`).
`scripts/build-perl.ps1` ruft es ohne Änderungen am Quellcode auf. Besonderheiten:

| Einstellung | Grund |
|---|---|
| `LINK_DBG=-s -static` | GCC-Laufzeit und winpthreads werden eingebunden statt als DLL verlangt; `-s` entfernt Debug-Informationen |
| UCRT statt `msvcrt` | aktuelle C-Laufzeit, Bestandteil von Windows 10 und 11 |
| `USE_NO_REGISTRY=define` | Perl liest keine Modulpfade aus der Registry, z. B. von einem anderen Perl |
| `mingw32-make.exe` als `gmake.exe` kopiert | Perls Makefile ruft diesen Namen auf |
| Umgebung mit minimalem PATH | Cygwin, Git oder Strawberry Perl auf dem Build-Rechner beeinflussen das Ergebnis nicht |
| `USERNAME`, `EMAIL` = `perl4latex` | Perl schreibt beides in seine Konfiguration; sonst stünde dort der Name des Kontos |
| `NoDefaultCurrentDirectoryInExePath` entfernt | ist die Variable gesetzt, startet das Makefile sein frisch gebautes `perl.exe` nicht |

Danach wird die Installation verkleinert: Dokumentation, C-Header, `.a`-Dateien und
Hilfsprogramme entfallen, **alle Module bleiben**. Ein stärkeres Ausdünnen spart
wenig und könnte andere von MiKTeX gestartete Perl-Skripte (z. B. `pdfcrop`)
beschädigen.

**Verschiebbar:** Perl findet seine Module relativ zum Ort seiner DLL. Nur
`Config.pm` und `Config_heavy.pl` enthalten feste Build-Ordner. Sie werden nach dem
Vorbild von TeX Live so angepasst, dass sie den tatsächlichen Ordner nennen
(`scripts/lib/relocate-config.pl`).

**DLLs:** Alle Programme und Module benötigen nur DLLs, die zu Windows gehören.
`scripts/lib/check-imports.pl` prüft das bei jedem Build.

## 5. Was fehlt gegenüber TLPerl?

TLPerl enthält zusätzliche CPAN-Module (z. B. LWP, JSON::XS, Win32API::*), die
TeX Live selbst braucht. Perl4LaTeX enthält die Module, die zu Perl gehören, und
drei Zusatzmodule für `latexindent`. Latexmk benötigt keine weiteren. Ermittelt aus `latexmk.pl` 4.88:
`Config, Cwd, Digest::MD5, Encode (+Encode::Byte für cp1252), File::Basename,
File::Copy, File::Find, File::Glob, File::Path ≥ 2.08, File::Spec::Functions,
FileHandle, List::Util, Time::HiRes, Unicode::Normalize, Win32, sigtrap`
(`config/required-perl-modules.txt`).

**latexindent** (Formatieren, in LaTeX Workshop wählbar) wird bei MiKTeX über Perl
gestartet und braucht YAML::Tiny, File::HomeDir und dessen Abhängigkeit File::Which.
Diese drei bestehen aus reinem Perl, sind zusammen rund 110 KB groß und werden von
`stage-perl.ps1` nach `perl/site/lib` gelegt. Win32::Unicode und Win32::API verwendet
latexindent nur in seiner eigenständigen `.exe`-Fassung, nicht unter MiKTeX. Mit TLPerl
funktioniert latexindent nicht, dort fehlen die Module.

Von den in MiKTeX 26.5 installierten Skripten fehlen sonst nur optionale Module
(farbige Ausgabe von `texcount`) und die Module für `xdv2pdf_mergemarks` (PDF::Reuse).

## 6. Einschränkung: Unicode-Pfade

Perl findet seine Module **nicht**, wenn der Installationspfad Zeichen enthält, die
in der Windows-ANSI-Codepage (deutsches Windows: 1252) nicht darstellbar sind
(z. B. `Ω`, `中文`). Leerzeichen, Umlaute und `ß` funktionieren. Der
Installer lehnt ungeeignete Ordner mit verständlicher Meldung ab. Betroffen sind
z. B. Benutzer, deren Windows-Benutzername solche Zeichen enthält; sie müssen
einen anderen Ordner wählen (z. B. `C:\Perl4LaTeX`).

## 7. Unterstützte Windows-Versionen

Windows 10 und 11, 64 Bit (x64). Unter Windows 11 auf ARM64 sollte das Paket über die
x64-Emulation laufen (nicht getestet). Installer: `MinVersion=10.0`,
`ArchitecturesAllowed=x64compatible`. Was tatsächlich getestet wurde, steht im
[Testbericht](TESTREPORT.md).

## 8. Werkzeugwahl: Inno Setup

* Inno Setup erfüllt alle Anforderungen: Installation ohne Administratorrechte
  (`PrivilegesRequired=lowest`), Deinstallationseintrag in den
  Windows-Einstellungen, stabile `AppId` für Upgrades, Deutsch/Englisch,
  Pascal-Skript für die PATH-Logik, keine Laufzeitabhängigkeit, kostenlos.
* MSI/WiX wäre deutlich komplexer ohne Vorteil für diesen Anwendungsfall.
* Version 7.1.1, offizieller Download von GitHub `jrsoftware/issrc`; SHA-256 und
  Authenticode-Signatur („Pyrsys B.V.“) werden vor der Installation geprüft.

## Quellen

* Perl: <https://www.cpan.org/src/5.0/>, im Quellarchiv `README.win32`,
  `win32/GNUmakefile`, `Artistic`, `Copying`, `README`
* metaCPAN-API: <https://fastapi.metacpan.org/>
* WinLibs: <https://winlibs.com/>, <https://github.com/brechtsanders/winlibs_mingw>
* GCC Runtime Library Exception: <https://www.gnu.org/licenses/gcc-exception-3.1.html>
* TLPerl: `tlpkg/tlperl/README.TEXLIVE` aus dem TeX-Live-Netzwerkinstaller;
  Auskunft der Liste `tex-live@tug.org`, Dezember 2026
* Latexmk: `latexmk.pl` 4.88 aus MiKTeX 26.5
* Inno Setup: <https://jrsoftware.org/isdl.php>, <https://jrsoftware.org/files/is/license.txt>,
  <https://jrsoftware.org/ishelp/>
