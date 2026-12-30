# Änderungsprotokoll

Format angelehnt an [Keep a Changelog](https://keepachangelog.com/de/);
Projektversionen nach [Semantic Versioning](https://semver.org/lang/de/).
Jeder Eintrag nennt Projektversion, Perl-Version und Upstream-Archiv.

## [1.0.0] – noch nicht veröffentlicht

Erste Version.

* Perl 5.42.0 (MSWin32-x64-multi-thread) = `tlpkg/tlperl` aus TeX Live 2026,
  Netzwerkinstaller-Schnappschuss `install-tl-20260301`
  (SHA-256 `16894548ee3812727581dde08ceb7053d0e4a64bfdbdef2e9dd152930664de93`).
* Benutzerbezogene Installation nach `%LOCALAPPDATA%\TLPerl` ohne Adminrechte,
  Benutzer-PATH-Eintrag, Erkennung anderer Perl-Installationen, Prüfung des
  Installationspfads (ANSI-Codepage, Länge, fremde Dateien), Selbsttest.
* Deutsch/Englisch.
* Herausgeber und Copyright-Inhaber: Thomas Erben.
* Wartungswerkzeug prüft Referenz und Kandidat vor der ersten Perl-Ausführung.
* Build schützt belegte Staging-Ordner. Upgrades prüfen Installationsort und
  Paketdateiliste, bevor sie die alte Laufzeit ersetzen. Das Setup nennt
  dabei die störende Datei und lässt sich nach einem abgebrochenen Upgrade
  einfach erneut ausführen.
* Setup meldet Fehler beim Selbsttest oder Schreiben des PATH mit Exitcode 10.
  Der Registry-Typ bleibt erhalten. Die Deinstallation entfernt höchstens einen
  selbst ergänzten Eintrag. Der Hinweis auf anderes Perl berücksichtigt die Suchreihenfolge.
* Tests für belegtes Staging, zusätzliche und veraltete Module, abgebrochenes
  Upgrade, REG_SZ, nachträglich ergänzte
  PATH-Einträge und fehlgeschlagenen Selbsttest. Die MiKTeX-Vorbereitung in CI
  prüft den Exitcode jedes Aufrufs.
