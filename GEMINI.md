# SN — ingresso per Gemini e Antigravity

Connessione sviluppo ripristinata il 3 dicembre: unità `sn-ios-dev` attiva
transitoriamente su `192.168.1.251:3000`; vedere `ios/README.md`.

Prima di riprendere SN leggi [AGENTS.md](AGENTS.md), tutto
[il manuale](docs/MANUALE-PROGETTO.md), poi [stato](docs/STATO-IOS.md) e
[ripresa](docs/PROSSIMA-SESSIONE.md). Queste fonti prevalgono sui vecchi prompt.
Per Antigravity: [guida e percorsi condivisi](docs/ANTIGRAVITY.md).
Per il restyling web sulla direzione iOS, seguire il
[brief visuale web/iOS](docs/BRIEF-ANTIGRAVITY-PARITA-UI-IOS.md).

Il checkpoint del 3 dicembre 2026 chiude lo sviluppo di M3. Rimangono
i collaudi multi-account Supabase di M2 e M3, il picker album reale e
VoiceOver sui nuovi percorsi. [Stato iOS](docs/STATO-IOS.md).

Usa la skill locale `.agents/skills/sn-ios-xtool/SKILL.md` per SwiftPM/xtool Linux.
Build con xtool esistente; accesso/installazione con copia ufficiale 1.24.0 separata,
come in [ios/README.md](ios/README.md). Non confondere build, installazione e runtime.
Endpoint operativo nel README iOS: ricontrolla rete e servizio prima di cambiarli.

Preserva lavoro locale e protocolli esistenti. Escludi da letture, ricerche, diff,
staging e invii .env, credenziali, chiavi/token privati, firme e config provider/auth.
Sviluppo e ripresa non autorizzano deploy, spesa o interventi cloud. Quota residua
non osservabile: nessuna percentuale inventata.
