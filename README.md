# SN

SN è un social per piccoli gruppi di amici. Ha un feed cronologico finito,
profili privati per impostazione predefinita e messaggi con cifratura end-to-end.
L’interfaccia è disponibile in italiano e inglese, senza pubblicità.

## Prova la demo

Con Node.js 26 e npm, dalla radice del repository:

```bash
npm ci
npm run dev
```

Apri [la demo locale](http://127.0.0.1:3000/demo). Puoi esplorare il feed,
i profili e le interazioni senza un account o un progetto Supabase. La demo
conserva i dati nel browser.

## Cosa puoi fare

| Web | App iOS in sviluppo |
| --- | --- |
| Pubblicare post, storie e caroselli, partecipare a sondaggi e gestire album collaborativi. | Consultare il feed, pubblicare, vedere storie, visitare profili e gestire le relazioni. |
| Organizzare cerchie ed eventi e usare chat cifrate dirette e di gruppo. | Gestire cerchie e inviti ai gruppi, scambiare testo e foto cifrati nella chat diretta. |

Su iOS sono disponibili anche notifiche interne con stato letto individuale
e preferenze sulle menzioni, gestione dei blocchi e condivisioni interne.
La chat diretta include ricevute, messaggi
temporanei, eliminazione e recupero degli invii incerti. Restano aperti i
collaudi Supabase multi-account.
[Stato iOS e verifiche](docs/STATO-IOS.md).

## Sviluppo e test

Il web usa Next.js, React, TypeScript e Supabase/Postgres. Il client nativo usa
SwiftUI, SwiftPM e xtool su Linux, con installazione di sviluppo su iPhone via USB.
[Guida iOS](ios/README.md).

```bash
npm run check
npx playwright install chromium
npm run test:e2e
```

`npm run check` esegue lint, typecheck, test e build. La suite e2e usa
Playwright. Prima di intervenire sul progetto, leggi
[AGENTS.md](AGENTS.md) e il [manuale operativo](docs/MANUALE-PROGETTO.md).

## Documentazione

- [Prodotto](PRODUCT.md), [architettura](docs/ARCHITETTURA.md) e [crittografia](docs/CRITTOGRAFIA.md)
- [Roadmap](docs/ROADMAP.md), [risultati dei test](docs/TEST-RESULTS.md) e [indice](docs/INDICE-DOCUMENTAZIONE.md)
- [Ripresa dello sviluppo](docs/PROSSIMA-SESSIONE.md), [Antigravity e Gemini](docs/ANTIGRAVITY.md) e [OpenCode](docs/OPENCODE.md)
- [Verifica prima del rilascio](docs/VERIFICA.md) e [backup e ripristino](docs/BACKUP.md)

Per un’istanza con account reali serve un progetto Supabase dedicato. Prima di
invitare utenti, completa le prove di accesso, email, Storage, RLS e ripristino
descritte nella checklist.

Il repository è pubblico e usa `UNLICENSED`.
