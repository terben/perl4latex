TLPerl – Perl für Latexmk unter Windows
=======================================

Installer-Version:   @INSTALLER_VERSION@
Perl-Version:        @PERL_VERSION@ (64 Bit)
Herkunft:            TeX Live @TL_RELEASE@, Ordner tlpkg/tlperl
Upstream-Archiv:     @UPSTREAM_URL@
SHA-256 des Archivs: @UPSTREAM_SHA256@

Was ist das?
------------
Dieser Ordner enthält eine kompakte Perl-Laufzeitumgebung („TLPerl“) aus
TeX Live. Sie wird benötigt, damit MiKTeX das Programm „latexmk“ ausführen
kann. Der Installer hat den Ordner „perl\bin“ zum PATH Ihres Benutzerkontos
hinzugefügt.

Prüfen (in einer NEU geöffneten PowerShell oder Eingabeaufforderung):

    perl -v
    latexmk -v

Deinstallation: Windows-Einstellungen > Apps > Installierte Apps > TLPerl.
Dabei werden nur die Dateien in diesem Ordner und der vom Installer selbst
hinzugefügte PATH-Eintrag entfernt.

Lizenzen: siehe Ordner „licenses“ (THIRD-PARTY-NOTICES.md).
Dies ist kein offizielles Produkt von TeX Live, Perl oder MiKTeX.

-------------------------------------------------------------------------

TLPerl – Perl for Latexmk on Windows

This folder contains a compact Perl runtime ("TLPerl") taken unmodified from
TeX Live. It lets MiKTeX run "latexmk". The installer added "perl\bin" to your
user PATH. Check with "perl -v" and "latexmk -v" in a NEW terminal window.
Uninstall via Windows Settings > Apps > Installed apps > TLPerl; only the files
in this folder and the PATH entry added by the installer are removed.
Licenses: see the "licenses" folder. Not an official TeX Live, Perl or MiKTeX product.
