# SN — ingresso per Gemini

Leggi [AGENTS.md](AGENTS.md) e tutto [il manuale](docs/MANUALE-PROGETTO.md), poi
[stato iOS](docs/STATO-IOS.md) e [ripresa](docs/PROSSIMA-SESSIONE.md) prima di agire.
Questi documenti prevalgono sui prompt storici e sui vecchi checkpoint locali.

Al 21 novembre 2026 foto e video M2 sono implementati, installati e confermati
funzionanti dal proprietario; viewer privati implementati. Il bug di preparazione
video era l'estensione temporanea `.source`: ora importazione condivisa con
estensione mov/mp4/m4v e nome casuale. Video 20 MB / 20 s; limite sorgente 64 MiB.
La migrazione `20261121183220_video_file_limit.sql` è già applicata a `sndb` con
consenso: non riapplicarla. Restano prove manuali VoiceOver, background e ruoli
viewer cloud multi-account, elencate nella [matrice](docs/IOS-M2-VERIFICA.md).

SwiftPM + xtool su Linux, iPhone USB; comandi e limiti in [ios/README.md](ios/README.md).
Non ripetere tappe concluse senza regressione. Usa Graphify secondo AGENTS.md.
Non leggere o inviare .env, credenziali, chiavi/token privati, firme o configurazioni
provider/auth. Preserva i file locali esclusi dal commit. Nessun nuovo deploy,
costo o intervento cloud è autorizzato da questo documento. Quota residua non osservabile.

Prove e conferma: [verbale](docs/evidence/ios-m2-owner-acceptance-2026-11-21.md).
