# TLPerl-Installer für Windows

Ein kleiner Windows-Installer, der **TLPerl** – die kompakte Perl-Laufzeit aus
TeX Live – installiert, damit **Latexmk unter MiKTeX** funktioniert. Gedacht für
Leserinnen und Leser eines LaTeX-Lehrbuchs, die mit VS Code, LaTeX Workshop,
MiKTeX und Latexmk arbeiten.

* Offline-Installer (≈ 9 MB), keine Administratorrechte, keine weiteren Abhängigkeiten
* Installiert nach `%LOCALAPPDATA%\TLPerl`, ergänzt den Benutzer-PATH
* Lässt andere Perl-Installationen, MiKTeX und VS Code unangetastet
* Sauberes Upgrade und Deinstallation über die Windows-Einstellungen
* Oberfläche Deutsch/Englisch

> Inoffiziell: kein Produkt von TeX Live/TUG, Perl oder MiKTeX.

## Für Anwender

→ **[docs/INSTALLATION.md](docs/INSTALLATION.md)** (Herunterladen, ausführen,
VS Code neu starten) und **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)**.

## Für den Betreiber

```powershell
# einmalig: Inno Setup (festgelegte Version) ohne Adminrechte installieren
powershell -ExecutionPolicy Bypass -File scripts\install-build-tools.ps1

# Installer bauen -> dist\TLPerl-Setup-<ver>-perl<perl>-tl<jahr>-x64.exe (+ .sha256)
powershell -ExecutionPolicy Bypass -File scripts\build.ps1

# Tests (installiert/deinstalliert wirklich; PATH wird gesichert und wiederhergestellt)
powershell -ExecutionPolicy Bypass -File scripts\test.ps1

# Neue TLPerl-Version verfügbar?
powershell -ExecutionPolicy Bypass -File scripts\update-upstream.ps1 -CheckOnly
```

Ausführlich: **[docs/MAINTENANCE.md](docs/MAINTENANCE.md)**.

## Aufbau

| Pfad | Inhalt |
|---|---|
| `config/` | `upstream.json` (zentrale Upstream-Konfiguration: URLs, SHA-256, Versionen), `project.json` (Projektversion, stabile AppId) |
| `installer/` | Inno-Setup-Skript |
| `scripts/` | Build, Beschaffung, Tests, Upstream-Update |
| `tests/` | LaTeX-Testdokumente, Upgrade-Baseline, CI-Hilfsskript |
| `licenses/` | Lizenztexte der weiterverteilten Komponenten |
| `docs/` | Anleitungen, Recherche, Lizenzen, Testbericht |
| `.github/workflows/` | Build + Test auf Windows-Runner, Release-Entwurf bei Tags |

## Versionen

Installer `1.0.0` · Perl `5.42.0` · TeX Live `2026` (Schnappschuss 2026-03-01).
Siehe [CHANGELOG.md](CHANGELOG.md).

## Lizenz

Der Projektcode steht unter der [MIT-Lizenz](LICENSE). **Sie gilt nicht für
Perl/TLPerl und die übrigen weiterverteilten Komponenten** – siehe
[licenses/THIRD-PARTY-NOTICES.md](licenses/THIRD-PARTY-NOTICES.md) und
[docs/LICENSING.md](docs/LICENSING.md).

## AI Assistance

Dieses Projekt ist mit Unterstützung von **Claude** (Modell Claude Opus 5.5 von
Anthropic, eingesetzt über Claude Code) entstanden.

OpenAI Codex hat anschließend ein Code-Review durchgeführt und die daraus
entstandenen Änderungen an Build, Installer und Regressionstests umgesetzt.
Die Ergebnisse stehen im [Testbericht](docs/TESTREPORT.md).

**Beitrag von Claude:**

- Recherche zu TLPerl, Upstream-Quellen, Plattformen und Lizenzen
  ([docs/RESEARCH.md](docs/RESEARCH.md), [docs/LICENSING.md](docs/LICENSING.md)).
- Der größte Teil des Quellcodes: Inno-Setup-Skript, PowerShell-Skripte für
  Beschaffung, Build, Tests und Upstream-Update, GitHub-Actions-Workflow.
- Die Dokumentation einschließlich Wartungsanleitung und Testbericht.
- Ausführung der automatisierten Tests auf einem lokalen Windows-System und
  in der CI, Analyse der Fehler und deren Behebung.

**Beitrag des Projektbetreibers:**

- Ziele, Anforderungen und verbindliche Freigabekriterien.
- Alle Entscheidungen (z. B. Lizenz, Sichtbarkeit des Repositorys,
  Veröffentlichung).
- Prüfung der Ergebnisse und Verantwortung für das veröffentlichte Projekt.
- Manuelle Tests, die eine KI nicht durchführen kann (Bedienung der
  Installer-Oberfläche, VS Code, saubere Testumgebung); Stand siehe
  [docs/TESTREPORT.md](docs/TESTREPORT.md).

Commits, an denen Claude mitgewirkt hat, tragen die Zeile
`Co-Authored-By: Claude …`. Prüfsummen und Aussagen zur Authentizität stammen
nicht aus dem Modellwissen, sondern wurden aus den Upstream-Dateien berechnet
bzw. per GPG-Signatur geprüft (siehe [docs/RESEARCH.md](docs/RESEARCH.md)).
