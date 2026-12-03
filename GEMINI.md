# SN — ingresso per Gemini e Antigravity

Prima di riprendere SN leggi [AGENTS.md](AGENTS.md), tutto
[il manuale](docs/MANUALE-PROGETTO.md), poi [stato](docs/STATO-IOS.md) e
[ripresa](docs/PROSSIMA-SESSIONE.md). Queste fonti prevalgono sui vecchi prompt.
Per Antigravity: [guida e percorsi condivisi](docs/ANTIGRAVITY.md).

Il checkpoint del 3 dicembre 2026 include notifiche interne e preferenza
sulle menzioni in M3.4 e risposte ai commenti in M3.2. M2 è implementata, con collaudo dei viewer su
Supabase ancora aperto. Riprendi dalle verifiche e dai residui M3 elencati
nello [stato iOS](docs/STATO-IOS.md).

Usa la skill locale `.agents/skills/sn-ios-xtool/SKILL.md` per SwiftPM/xtool Linux.
Build con xtool esistente; accesso/installazione con copia ufficiale 1.24.0 separata,
come in [ios/README.md](ios/README.md). Non confondere build, installazione e runtime.
Endpoint operativo nel README iOS: ricontrolla rete e servizio prima di cambiarli.

Preserva lavoro locale e protocolli esistenti. Escludi da letture, ricerche, diff,
staging e invii .env, credenziali, chiavi/token privati, firme e config provider/auth.
Sviluppo e ripresa non autorizzano deploy, spesa o interventi cloud. Quota residua
non osservabile: nessuna percentuale inventata.
