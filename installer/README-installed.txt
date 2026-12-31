Perl4LaTeX – kleines Perl für Latexmk unter Windows
===================================================

Installer-Version:  @INSTALLER_VERSION@
Perl-Version:       @PERL_VERSION@ (64 Bit)
Projektseite:       @PROJECT_URL@
Bauskripte dazu:    @PROJECT_URL@/tree/v@INSTALLER_VERSION@
Perl-Quellcode:     @SOURCE_URL@
SHA-256:            @SOURCE_SHA256@
Kompiliert mit:     @COMPILER@

Was ist das?
------------
Dieser Ordner enthält ein kompaktes Perl. Es wird benötigt, damit MiKTeX das
Programm „latexmk“ ausführen kann, mit dem z. B. Visual Studio Code
(LaTeX Workshop) Ihre Dokumente übersetzt. Der Installer hat den Ordner
„perl\bin“ zum PATH Ihres Benutzerkontos hinzugefügt.

Prüfen (in einer NEU geöffneten PowerShell oder Eingabeaufforderung):

    perl -v
    latexmk -v

Deinstallation: Windows-Einstellungen > Apps > Installierte Apps > Perl4LaTeX.
Dabei werden nur die Dateien in diesem Ordner und der vom Installer selbst
hinzugefügte PATH-Eintrag entfernt.

Lizenzen: siehe Ordner „licenses“ (THIRD-PARTY-NOTICES.md).
Dies ist kein offizielles Produkt der Perl-Entwickler oder von MiKTeX.

-------------------------------------------------------------------------

Perl4LaTeX – a small Perl for Latexmk on Windows

This folder contains a compact Perl built from the official Perl source code.
It lets MiKTeX run "latexmk". The installer added "perl\bin" to your user PATH.
Check with "perl -v" and "latexmk -v" in a NEW terminal window.
Uninstall via Windows Settings > Apps > Installed apps > Perl4LaTeX; only the
files in this folder and the PATH entry added by the installer are removed.
Licenses: see the "licenses" folder. Not an official Perl or MiKTeX product.
