# Recherche: TLPerl als eigenständige Perl-Laufzeit für Latexmk/MiKTeX

Stand: 22.12.2026. Alle Aussagen wurden – soweit nicht anders vermerkt – durch
eigene Prüfung der offiziellen Dateien belegt (Download, Entpacken, Ausführen).
Die Webseiten von tug.org verweigern automatisierten Abrufen den Zugriff (HTTP 403);
deshalb stützt sich diese Recherche vorrangig auf die **offiziellen Dateien selbst**
(Archive, Skripte, Schlüssel, README-Dateien), die über die CTAN-/TUG-Mirrors
abrufbar sind.

## 1. Wie wird TLPerl bereitgestellt?

* TeX Live enthält für Windows eine eigene Perl-Distribution („TLPerl“) im Ordner
  `tlpkg/tlperl`. Sie wird von `install-tl` und `tlmgr` unter Windows verwendet.
* `tlpkg/tlperl/README.TEXLIVE` (TL 2026, gemeinfrei) sagt wörtlich:
  > This directory contains Perl 5.42.0 compiled for Windows.
  > The only purpose of this Perl is to provide support on Windows for
  > Perl scripts shipped with TeX Live. It is not intended for general use.
  > The sources and notes on compilation can be found in Master/source/tlperl.
* **Konsequenz:** TLPerl ist upstream nicht als allgemeine Perl-Distribution
  gedacht. Für Latexmk funktioniert es (siehe Tests), aber TeX Live gibt dafür
  keine Zusage. Dieses Projekt ist deshalb klar als **inoffiziell** gekennzeichnet.

## 2. Kann TLPerl vollständig aus dem Netzwerkinstaller extrahiert werden?

**Ja.** Der Windows-Netzwerkinstaller `install-tl.zip` enthält `tlpkg/tlperl`
vollständig (er braucht es selbst, um `install-tl` auszuführen).

| Archiv | Größe | Wurzelordner | Perl | Dateien in `tlpkg/tlperl` |
|---|---|---|---|---|
| `historic/systems/texlive/2026/install-tl.zip` (Release-Schnappschuss) | 25 736 787 B | `install-tl-20260301` | 5.42.0 | 2002 |
| `systems/texlive/tlnet/install-tl.zip` (aktuell, 22.12.2026) | 25 148 569 B | `install-tl-20261222` | 5.42.0 | 2002 (bitidentisch mit Schnappschuss) |
| `historic/systems/texlive/2025/tlnet-final/install-tl.zip` | 36 160 153 B | `install-tl-20260301` | 5.40.1 | 2045 (inkl. `.pdb`-Debugdateien) |

Alternativ gäbe es `archive/tlperl.windows.tar.xz` im tlnet-Repository. Es wurde
nicht gewählt, weil (a) die Aufgabe den Netzwerkinstaller vorsieht, (b) ZIP unter
Windows ohne Zusatzwerkzeug entpackt werden kann (xz nicht) und (c) die
`install-tl.zip`-Dateien eigene signierte Prüfsummen haben.

## 3. Welche Upstream-Quelle wird festgelegt (Reproduzierbarkeit)?

* Die Datei im aktuellen `tlnet` wird laufend ersetzt (Datum im Wurzelordner) und
  eignet sich daher **nicht** zum Festpinnen.
* Bei Abruf über den Redirector `mirror.ctan.org` wurden `.sha512` und `.sha512.asc`
  von **unterschiedlich aktuellen Mirrors** geliefert → die Signaturprüfung schlug
  fehl („BAD signature“). Für Prüfungen muss deshalb ein **fester Mirror** genutzt werden.
* Das TUG-„historic“-Archiv ist dauerhaft und mehrfach gespiegelt
  (u. a. `ftp.math.utah.edu/pub/tex/historic`, `ftp.tu-chemnitz.de/pub/tug/historic`).
  Die Datei `historic/systems/texlive/2026/install-tl.zip` war auf beiden Mirrors
  bitidentisch (SHA-256 `16894548…64de93`).
* **Festgelegt:** TL-2026-Release-Schnappschuss (`config/upstream.json`).

### Authentizität

* TeX Live signiert die Prüfsummendateien (`*.sha512.asc`) mit dem Schlüssel
  „TeX Live Distribution <tex-live@tug.org>“, Fingerabdruck
  `C78B 82D8 C795 12F7 9CC0 D7C8 0D5E 5D91 06BA B6BC` (Signatur-Unterschlüssel
  `D8F2 F860 57A8 57E4 2A88 106A 4CE1 877E 1943 8C70`, gültig bis 2027-07-13,
  wird laut TL-eigener Anleitung `tlpkg/gpg/tl-key-extension.txt` jährlich verlängert).
  Der Fingerabdruck steht in `tl-key-extension.txt` im offiziellen Archiv; die
  Veröffentlichung auf <https://tug.org/texlive/gpg.html> konnte wegen HTTP 403 nicht
  automatisiert gegengeprüft werden (→ offene Frage, manuell im Browser prüfen).
* Für den Release-Schnappschuss `historic/…/2026/install-tl.zip` gibt es **keine**
  eigene `.sha512`/`.asc`. Die Authentizität wurde **indirekt** belegt: Alle
  2002 Dateien in `tlpkg/tlperl` sind per SHA-256 identisch mit denen im
  GPG-signierten aktuellen `tlnet`-Installer (Signatur gültig, SHA-512 gültig).
  Das automatisiert `scripts/update-upstream.ps1`.
* `tlnet-final/2025` hat eine eigene, gültige Signatur (direkt geprüft).

## 4. Welche Dateien braucht eine portable Laufzeit?

* Der **komplette** Ordner `tlpkg/tlperl` (`bin`, `lib`, `site`) wird übernommen,
  unverändert. Perl ermittelt `@INC` relativ zum Ort von `perlXYZ.dll`
  (`..\lib`, `..\site\lib`) – getestet: Kopie in beliebigen Ordner funktioniert,
  `@INC` enthält nur Pfade innerhalb der Kopie.
* `bin` enthält `perl.exe`, `perl542.dll`, `vcruntime140.dll`, `vcruntime140_1.dll`
  → **keine** separate Visual-C++-Laufzeit nötig.
* Ein Ausdünnen (z. B. Entfernen von LWP/HTTP-Modulen) wurde bewusst **nicht** vorgenommen:
  geringer Platzgewinn (Installer 8,9 MB), aber Risiko, dass andere von MiKTeX
  gestartete Perl-Skripte (z. B. `pdfcrop`, `texcount`) Module vermissen.
* Von Latexmk 4.88 benötigte Module (ermittelt aus `latexmk.pl`):
  `Config, Cwd, Digest::MD5, Encode (+Encode::Byte für cp1252), File::Basename,
  File::Copy, File::Find, File::Glob, File::Path ≥ 2.08, File::Spec::Functions,
  FileHandle, List::Util, Time::HiRes, Unicode::Normalize, Win32, sigtrap`
  → alle vorhanden (`config/required-perl-modules.txt`).

## 5. Funktioniert TLPerl mit MiKTeX und Latexmk – ohne TeX Live?

**Ja (getestet).** Ohne Perl meldet MiKTeX:
`MiKTeX could not find the script engine 'perl' which is required to execute 'latexmk'.`
MiKTeX sucht `perl.exe` über den `PATH`. Mit TLPerl im Benutzer-PATH laufen
`latexmk -v`, LuaLaTeX, pdfLaTeX, biblatex/Biber (Biber ist bei MiKTeX ein
eigenständiges Programm und braucht kein Perl). Es ist **keine** TeX-Live-
Installation nötig. Details: `docs/TESTREPORT.md`.

## 6. Einschränkung: Unicode-Pfade

TLPerl findet seine Module **nicht**, wenn der Installationspfad Zeichen enthält,
die in der Windows-ANSI-Codepage (deutsches Windows: 1252) nicht darstellbar sind
(getestet mit `Ω`, `α`, `中文`: `Can't locate Cwd.pm in @INC`). Leerzeichen,
Umlaute und `ß` funktionieren. Der Installer prüft das und lehnt solche Ordner
mit verständlicher Meldung ab. Betroffen wären z. B. Benutzer, deren
Windows-Benutzername (und damit `%LOCALAPPDATA%`) solche Zeichen enthält; sie
müssen einen anderen Ordner wählen (z. B. `C:\TLPerl`).

## 7. Unterstützte Windows-Versionen und Architekturen

Aus `install-tl-windows.bat` (TL 2026):

* „32-bit no longer supported.“
* „TeX Live is officially supported on Windows 10 and later.“
  („Windows 7 and 8 should mostly work.“)
* ARM64: „only Windows 11 and higher have x86_64 emulation.“

→ Installer: `MinVersion=10.0`, `ArchitecturesAllowed=x64compatible`
(x64 sowie ARM64 unter Windows 11). Getestet nur auf Windows 10 x64 (siehe Testbericht).

## 8. Lizenzen

Siehe `docs/LICENSING.md`.

## 9. Werkzeugwahl: Inno Setup

* Inno Setup erfüllt alle Anforderungen: Installation ohne Administratorrechte
  (`PrivilegesRequired=lowest`), Benutzer-Deinstallationseintrag in den
  Windows-Einstellungen, stabile `AppId` für Upgrades, Deutsch/Englisch,
  Pascal-Skript für PATH-Logik, keine Laufzeitabhängigkeit, kostenlos.
* MSI/WiX wäre deutlich komplexer (Komponentenregeln, Upgrade-Codes) ohne Vorteil
  für diesen Anwendungsfall.
* Version: Inno Setup **7.1.1** (aktuell am 22.12.2026), offizieller Download von
  GitHub `jrsoftware/issrc`, SHA-256 laut GitHub-Asset-Digest
  `8a5a6711…20b3f0`, Authenticode „Pyrsys B.V.“ – beides im Build geprüft.
* Lizenz: „Permission is granted to anyone to use this software for any purpose,
  including commercial applications“. Kommerzielle Nutzer werden *gebeten*
  (nicht verpflichtet), eine Lizenz zu erwerben (→ `docs/LICENSING.md`).

## Quellen

* TeX-Live-Archive: <https://ftp.tu-chemnitz.de/pub/tug/historic/systems/texlive/>,
  <https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/>,
  <https://mirror.ctan.org/systems/texlive/tlnet/>
* Darin: `tlpkg/tlperl/README.TEXLIVE`, `LICENSE.TL`, `LICENSE.CTAN`,
  `install-tl-windows.bat`, `tlpkg/gpg/` (Schlüsselbund, `tl-key-extension.txt`),
  `release-texlive.txt`
* Perl 5.42.0: <https://github.com/Perl/perl5/tree/v5.42.0> (`README`, `Artistic`, `Copying`),
  <https://www.cpan.org/src/5.0/perl-5.42.0.tar.gz> (+ `.sha256.txt`)
* Latexmk: `latexmk.pl` 4.88 aus MiKTeX 26.5 (`scripts/latexmk/latexmk.pl`)
* MiKTeX: <https://mirror.ctan.org/systems/win32/miktex/setup/windows-x64/>
* Inno Setup: <https://jrsoftware.org/isdl.php>, <https://jrsoftware.org/files/is/license.txt>,
  <https://jrsoftware.org/files/is7-whatsnew.htm>, <https://jrsoftware.org/ishelp/>
* Mozilla Public License 2.0: <https://www.mozilla.org/media/MPL/2.0/index.txt>
