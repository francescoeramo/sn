# SN — ingresso per Gemini e Antigravity

Prima di riprendere SN leggi [AGENTS.md](AGENTS.md), tutto
[il manuale](docs/MANUALE-PROGETTO.md), poi [stato](docs/STATO-IOS.md) e
[ripresa](docs/PROSSIMA-SESSIONE.md). Queste fonti prevalgono sui vecchi prompt.
Per Antigravity: [guida e percorsi condivisi](docs/ANTIGRAVITY.md).

Checkpoint 24 novembre 2026: M0/M0.5 concluse, M1 chiusa. M2 foto/video
funzionanti; audio, pausa, background e VoiceOver confermati dal proprietario.
Viewer cloud multi-account ancora aperti. Modifica nome/biografia M3.1 installata
con Verifying 100% e verificata su fixture iPhone; 89 XCTest Linux e 220 test server,
lint/typecheck e build Darwin passati. Build web fermata dall’avviso sicurezza Next.
Prova sul proprio account e accessibilità del nuovo form ancora da confermare;
poi proseguire M3.1 profili altrui/relazioni, un incremento alla volta.

Usa la skill locale `.agents/skills/sn-ios-xtool/SKILL.md` per SwiftPM/xtool Linux.
Build con xtool esistente; accesso/installazione con copia ufficiale 1.24.0 separata,
come in [ios/README.md](ios/README.md). Non confondere build, installazione e runtime.
Il backend Wi-Fi è `192.168.1.251:3000`: ricontrolla rete e servizio prima di cambiarli.

Preserva lavoro locale e protocolli esistenti. Escludi da letture, ricerche, diff,
staging e invii .env, credenziali, chiavi/token privati, firme e config provider/auth.
Sviluppo e ripresa non autorizzano deploy, spesa o interventi cloud. Quota residua
non osservabile: nessuna percentuale inventata.
