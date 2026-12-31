# Änderungsprotokoll

Format angelehnt an [Keep a Changelog](https://keepachangelog.com/de/);
Projektversionen nach [Semantic Versioning](https://semver.org/lang/de/).
Jeder Eintrag nennt Projektversion, Perl-Version und Compiler.

## [1.0.0] – noch nicht veröffentlicht

Erste Version.

* Perl 5.44.0 (MSWin32-x64-multi-thread), aus dem unveränderten Quellcode gebaut
  (SHA-256 `3b855066b92491cb40e86affb1ca57d1a388aa43e51b91c7806a32c2f65f96c3`)
  mit WinLibs GCC 16.2.0 (MinGW-w64 14.0.0, UCRT). Es werden nur DLLs benötigt,
  die zu Windows gehören.
* Zusatzmodule YAML::Tiny 1.78, File::HomeDir 1.006 und File::Which 1.27, damit auch
  `latexindent` (Formatieren von Dokumenten) funktioniert.
* Benutzerbezogene Installation nach `%LOCALAPPDATA%\Perl4LaTeX` ohne Adminrechte,
  Benutzer-PATH-Eintrag, Erkennung anderer Perl-Installationen, Prüfung des
  Installationspfads (ANSI-Codepage, Länge, fremde Dateien), Selbsttest.
* Upgrades prüfen Installationsort und Paketdateiliste, bevor sie das alte Perl
  ersetzen. Das Setup nennt dabei die störende Datei und lässt sich nach einem
  abgebrochenen Upgrade einfach erneut ausführen.
* Die Deinstallation entfernt nur eigene Dateien und höchstens den selbst
  ergänzten PATH-Eintrag. Gelingt das nicht, meldet sie es und merkt sich den Eintrag.
* Setup meldet Fehler beim Selbsttest oder Schreiben des PATH mit Exitcode 10.
* Deutsch/Englisch.
* Herausgeber und Copyright-Inhaber: Thomas Erben.

Vor der ersten Veröffentlichung hieß das Projekt „TLPerl-Installer“ und verpackte
TLPerl aus TeX Live. Gründe für den Wechsel: `docs/LICENSING.md`.
