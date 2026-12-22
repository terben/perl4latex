# Third-party notices / Hinweise zu Drittkomponenten

Der TLPerl-Installer enthält eine **unveränderte** Kopie des Ordners
`tlpkg/tlperl` aus dem offiziellen TeX-Live-Netzwerkinstaller (`install-tl.zip`).
Das Installer-Projekt selbst (Skripte, Inno-Setup-Skript, Dokumentation) steht
unter der MIT-Lizenz (`INSTALLER-LICENSE.txt`). **Diese MIT-Lizenz gilt nicht
für die unten genannten Komponenten.** Für das Gesamtpaket gibt es keine
einheitliche Lizenz; jede Komponente bleibt unter ihren eigenen Bedingungen.

The TLPerl installer contains an **unmodified** copy of `tlpkg/tlperl` from the
official TeX Live network installer. The installer project itself is MIT
licensed; that license does **not** apply to the components listed below.

| Komponente | Herkunft | Lizenz | Lizenztext |
|---|---|---|---|
| Perl-Interpreter und Kernmodule (`perl/bin`, `perl/lib`) | Perl 5, gebaut vom TeX-Live-Team | Perl-Lizenz: wahlweise GNU GPL Version 1 oder später **oder** Artistic License (1.0) | `perl/Artistic`, `perl/Copying`, `perl/README-LICENSING.txt` |
| Zusätzliche CPAN-Module in `perl/site/lib` (z. B. LWP, URI, HTTP::*, JSON, Cpanel::JSON::XS, Try::Tiny, TimeDate, Clone, Win32API::*) | CPAN, von TeX Live mitgeliefert | überwiegend „same terms as Perl itself“; maßgeblich ist jeweils der Lizenzabschnitt in der Moduldatei (POD) | in den Moduldateien selbst |
| Mozilla::CA (`perl/site/lib/Mozilla/CA.pm`, `cacert.pem`) | CPAN / Mozilla | Mozilla Public License 2.0 | `mozilla-ca/MPL-2.0.txt` |
| Microsoft Visual C++ Runtime (`perl/bin/vcruntime140.dll`, `vcruntime140_1.dll`) | Microsoft, von TeX Live mitgeliefert | Microsoft-Lizenzbedingungen für weiterverteilbaren Code („Distributable Code“) von Visual Studio | siehe `docs/LICENSING.md` (offene Frage) |
| Zusammenstellung „TLPerl“, `README.TEXLIVE` | TeX Live (TUG) | siehe `texlive/LICENSE.TL`; `README.TEXLIVE` ist gemeinfrei | `texlive/LICENSE.TL`, `texlive/README.TEXLIVE` |

## Quellcode / Source code

* Perl 5.42.0: <https://www.cpan.org/src/5.0/perl-5.42.0.tar.gz>
  (SHA-256 laut CPAN: `e093ef184d7f9a1b9797e2465296f55510adb6dab8842b0c3ed53329663096dc`)
* Bauanleitung und Quellen von TLPerl: TeX-Live-Subversion-Repository,
  Verzeichnis `Master/source/tlperl` (<https://tug.org/svn/texlive/trunk/Master/source/>),
  laut `README.TEXLIVE`.
* CPAN-Module: <https://metacpan.org/> (jeweils unter dem Modulnamen).

## Änderungen / Modifications

Die Dateien aus `tlpkg/tlperl` werden **nicht verändert**. Der Installer fügt
lediglich hinzu: `README.txt`, `TLPerl-Installer.json`, den Ordner
`licenses/` sowie die Deinstallationsdateien von Inno Setup.
Dies ist **kein offizielles Produkt** des TeX-Live-Teams, der TUG, von CTAN,
der Perl-Entwickler oder von MiKTeX. Bei Problemen mit diesem Installer bitte
nicht an diese Projekte wenden, sondern an das TLPerl-Installer-Projekt.

This is **not** an official product of TeX Live, TUG, CTAN, Perl or MiKTeX.
