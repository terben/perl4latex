# Lizenzen und Weiterverteilung

> Hinweis: Dies ist eine sorgfältige technische Zusammenstellung, **keine
> Rechtsberatung**. Offene Punkte sind am Ende ausdrücklich aufgeführt.

## Was wird weiterverteilt?

Der Installer enthält den Ordner `tlpkg/tlperl` aus dem offiziellen
TeX-Live-Netzwerkinstaller – **unverändert** – sowie eigene Begleitdateien.

| Bestandteil | Lizenz | Wie erfüllt |
|---|---|---|
| Eigener Code (Skripte, `.iss`, Doku, Tests) | MIT (`LICENSE`) | Lizenztext im Repository und als `licenses/INSTALLER-LICENSE.txt` installiert |
| Perl 5.42.0 (Interpreter, Kernmodule) | GPL ≥ 1 **oder** Artistic License 1.0 (Wahl des Empfängers) | `Artistic`, `Copying` (GPL 1) und der Lizenzabschnitt der Perl-README werden installiert; Copyright-Hinweise in den Moduldateien bleiben unverändert |
| CPAN-Module in `site/lib` (LWP, URI, HTTP::*, JSON, Cpanel::JSON::XS, Try::Tiny, TimeDate, Clone, Win32API, …) | überwiegend „same terms as Perl itself“ | Lizenzhinweise stehen in den unveränderten Moduldateien |
| Mozilla::CA (`cacert.pem`) | MPL 2.0 | MPL-Text wird installiert; die Datei liegt im Quelltextformat vor (MPL §3.1 erfüllt) |
| `vcruntime140.dll`, `vcruntime140_1.dll` | Microsoft-Lizenzbedingungen (Visual C++ Redistributable) | Unverändert aus TeX Live übernommen – siehe offene Frage 2 |
| TeX-Live-Zusammenstellung | `LICENSE.TL` | `LICENSE.TL` wird installiert; Hinweis „kein offizielles TeX-Live-Produkt“ in README und Notices |

`LICENSE.TL` verlangt bei Weitergabe veränderter Distributionen, Änderungen
deutlich zu kennzeichnen und nicht den Eindruck eines offiziellen Produkts zu
erwecken; ein eigenes Copyright auf das Gesamtpaket ist ausdrücklich untersagt.
Umsetzung: Die MIT-Lizenz gilt **nur** für den eigenen Projektcode (steht so in
`LICENSE` und `THIRD-PARTY-NOTICES.md`); die README nennt Herkunft und
„inoffiziell“; die einzigen Ergänzungen (README, JSON-Info, Lizenzordner,
Deinstaller) sind in `THIRD-PARTY-NOTICES.md` aufgeführt.

**Für das Gesamtpaket gibt es keine einheitliche Lizenz.** Formulierungen wie
„TLPerl-Installer ist MIT-lizenziert“ ohne diesen Zusatz sind zu vermeiden.

## Quellcode

* Wählt man für Perl die **Artistic License**, genügt bei Weitergabe von
  Programmdateien u. a. die Angabe, wo die Standardversion erhältlich ist (§ 4a).
* Wählt man die **GPL**, muss der Quellcode verfügbar gemacht werden.
* Umsetzung: `THIRD-PARTY-NOTICES.md` nennt den Perl-5.42.0-Quellcode auf CPAN
  (mit SHA-256) und den Ort der TLPerl-Bauquellen im TeX-Live-Repository
  (`Master/source/tlperl`, laut `README.TEXLIVE`).
* Entscheidung (30.12.2026): Dieses Projekt gibt Perl unter der **Artistic
  License** weiter. Der Perl-Quellcode wird Releases daher nicht beigelegt,
  vorbehaltlich der offenen Frage 1.

## Inno Setup

Inno Setup ist ein Werkzeug; der erzeugte Installer enthält nur die
Inno-Setup-Laufzeit. Lizenz: „Permission is granted to anyone to use this
software for any purpose, including commercial applications“ (Copyright-Hinweise
dürfen nicht entfernt werden). Die Hersteller **bitten** kommerzielle Nutzer
(Organisationen/Freiberufler mit mehr als 5000 USD Jahresumsatz, die Inno Setup
für gewinnorientierte Arbeit nutzen), eine Lizenz zu kaufen – laut FAQ
„not strictly required“.

## Offene Fragen

Zu beiden Punkten hat der Projektbetreiber Ende Dezember 2026 die Liste
`tex-live@tug.org` angefragt. **Eine Antwort steht aus.** Nach Eingang hier mit
Datum und Archivlink festhalten.

1. **Unveränderte Perl-Quellen:** § 4a der Artistic License (Weitergabe ohne
   Quellcode) gilt für die „Standard Version“. `perl -V` zeigt keine Patches, das
   ist aber kein Beweis. Die Bauquellen von TLPerl (`Master/source/tlperl`)
   konnten wegen HTTP 403 auf tug.org nicht automatisiert eingesehen werden.
   Verwendet TeX Live eigene Patches, ist neu zu prüfen, ob Quellcode
   beizulegen ist.
2. **Visual-C++-Laufzeit:** Microsoft beschränkt die Weitergabe von
   `vcruntime140.dll` und `vcruntime140_1.dll` auf
   [lizenzierte Visual-Studio-Nutzer](https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files?view=msvc-170).
   Diese dürfen sie auch den Distributoren ihrer Anwendungen erlauben
   ([Lizenz von Visual Studio Community 2022](https://visualstudio.microsoft.com/license-terms/vs2022-ga-community/),
   „Distributable Code“, „Third Party Distribution“). Zu klären:
   * Wurde TLPerl mit einem lizenzierten Visual Studio gebaut, und ist das
     TeX-Live-Team mit der Weitergabe durch dieses Projekt einverstanden?
   * Die Lizenz verlangt, dass Distributoren und Endnutzer Bedingungen
     zustimmen, die die DLLs schützen. Der Installer zeigt bisher keine
     Lizenzseite. Vorschlag: eine kurze Seite ergänzen (noch nicht entschieden).

   Ausweichlösung bei Ablehnung oder ausbleibender Antwort: Perl selbst mit
   MinGW-w64 bauen; dann entfallen die Microsoft-DLLs.

## Geklärt (30.12.2026)

* **Inno-Setup-Lizenzbitte:** Das Projekt ist kostenlos und nicht
  gewinnorientiert und an kein kommerzielles Produkt gebunden. Die Bitte an
  kommerzielle Nutzer betrifft es daher nicht.
* **Copyright-Inhaber** in `LICENSE` und Herausgeber des Installers:
  Thomas Erben.
