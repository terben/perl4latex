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
* Empfehlung für Releases (optional, siehe offene Frage 1): zusätzlich
  `perl-5.42.0.tar.gz` als Asset an das GitHub-Release hängen.

## Inno Setup

Inno Setup ist ein Werkzeug; der erzeugte Installer enthält nur die
Inno-Setup-Laufzeit. Lizenz: „Permission is granted to anyone to use this
software for any purpose, including commercial applications“ (Copyright-Hinweise
dürfen nicht entfernt werden). Die Hersteller **bitten** kommerzielle Nutzer
(Organisationen/Freiberufler mit mehr als 5000 USD Jahresumsatz, die Inno Setup
für gewinnorientierte Arbeit nutzen), eine Lizenz zu kaufen – laut FAQ
„not strictly required“.

## Offene Fragen

1. **Quellcode-Bereitstellung:** Reicht der Verweis auf CPAN/TeX-Live-SVN, oder
   soll jedes Release den Perl-Quellcode als Asset enthalten? (Sicherer, wenn man
   sich auf die GPL statt die Artistic License stützt.) Die genauen Bauquellen
   von TLPerl (`Master/source/tlperl`) konnten wegen HTTP 403 auf tug.org nicht
   automatisiert eingesehen werden.
2. **Visual-C++-Laufzeit:** Microsoft erlaubt Lizenznehmern von Visual Studio die
   Weitergabe der Laufzeit-DLLs als „Distributable Code“ zusammen mit einer
   Anwendung. TeX Live verteilt sie so; ob die Weitergabe durch Dritte (dieses
   Projekt) ebenfalls abgedeckt ist, ist nicht abschließend geklärt. Praxis
   zahlreicher Open-Source-Projekte; Risiko gering.
3. **Inno-Setup-Lizenzbitte:** Ob die Nutzung im Rahmen eines (kommerziell
   vertriebenen) Lehrbuchs als „commercial use“ im Sinne der Bitte gilt, muss
   der Projektbetreiber selbst entscheiden.
4. **Copyright-Inhaber in `LICENSE`:** derzeit „The TLPerl Installer project
   contributors“ – ggf. durch den eigenen Namen ersetzen.
