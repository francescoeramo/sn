# SN

<!-- sn-ios-context:start -->
> **Stato iOS al 24 novembre 2026:** M0/M0.5 concluse, M1 chiusa; M2 foto/video
> funzionanti, audio/pausa/background/VoiceOver confermati. Viewer cloud multi-account aperti.
> Modifica nome/biografia M3.1 implementata, installata e verificata con fixture su iPhone.
> [Stato](docs/STATO-IOS.md) · [Piano M2](docs/PIANO-IOS-M2.md) · [Ripresa](docs/PROSSIMA-SESSIONE.md)
> Restano prova reale e accessibilità del nuovo form; prossimo dominio M3.1 profili/relazioni.
> I verbali datati sotto sono storici; prevale lo stato corrente.
<!-- sn-ios-context:end -->

SN è un social per un piccolo gruppo di amici, con interfaccia in italiano e inglese. Ha un feed finito, profili privati per impostazione predefinita, nuovi messaggi cifrati e nessuna pubblicità.

## Prova la demo

```bash
npm install
npm run dev
```

Apri [http://127.0.0.1:3000/demo](http://127.0.0.1:3000/demo). La demo non richiede account o servizi esterni e salva i dati soltanto nel browser.

## Sviluppo

Il progetto usa Next.js 16, React 19, TypeScript, Supabase e Postgres. Prima di modificare il codice leggi [AGENTS.md](AGENTS.md) e il [manuale del progetto](docs/MANUALE-PROGETTO.md).

```bash
npm run lint
npm run typecheck
npm test
npm run build
npm run test:e2e
```

## Client iOS

Il client SwiftUI usa SwiftPM e xtool su Linux. I flussi M0 sono confermati dall'utente;
M0.5 (cifratura web ↔ iPhone con allegati) è verificata sul telefono con CryptoKit.
M1 è chiusa per lo sviluppo. M2 foto/video è funzionante, con audio, pausa,
background e VoiceOver confermati; viewer privati implementati, matrice cloud
multi-account ancora aperta. Modifica del proprio nome e biografia M3.1 installata
e verificata con fixture iPhone. Restano prova sul proprio account e accessibilità
del nuovo form; [stato e prossimo passo](docs/STATO-IOS.md).
Per Gemini/Antigravity leggere [GEMINI.md](GEMINI.md) e [la guida](docs/ANTIGRAVITY.md).
Comandi, evidenze e limiti sono in [ios/README.md](ios/README.md) e nella
[prova di interoperabilità](docs/IOS-CRYPTO-INTEROP.md).
Per lavorare con DeepSeek Flash leggi [docs/OPENCODE.md](docs/OPENCODE.md).

## Produzione

L’app reale richiede un progetto Supabase dedicato, le variabili descritte in [.env.example](.env.example) e tutte le migrazioni in `supabase/migrations/`. Non usare progetti o credenziali personali.

Prima di invitare persone reali completa la [checklist di verifica](docs/VERIFICA.md), configura la [manutenzione e i backup](docs/BACKUP.md) e prova Auth, email, Storage, RLS e ripristino su un ambiente dedicato.

## Documentazione

- [Prodotto e vincoli](PRODUCT.md)
- [Architettura](docs/ARCHITETTURA.md)
- [Crittografia della chat](docs/CRITTOGRAFIA.md)
- [Roadmap](docs/ROADMAP.md)
- [Risultati dei test](docs/TEST-RESULTS.md)

Il repository è pubblico ma non ha ancora una licenza open source: `UNLICENSED`.
