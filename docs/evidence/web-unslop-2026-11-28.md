# Web SN — rifinitura Unslop e verifica locale, 28 novembre 2026

## Perimetro ed evidenze

Home e componenti condivisi della web app, demo `/demo`, desktop/mobile,
tema chiaro/scuro. Revisione mirata di rendering, traduzione, link esterni,
limiti HTTP e ingresso delle scritture web. Non è un audit completo del backend,
del protocollo crittografico o dei servizi distribuiti.

| Segnale | Prima | Dopo | Condizioni |
| --- | --- | --- | --- |
| Accessibilità Lighthouse | 91 | 100 | Lighthouse 13.6.0, mobile, demo locale in sviluppo |
| Best practices Lighthouse | 96 | 100 | Stesse condizioni |
| Performance Lighthouse | 47 | 47 | Singola navigazione per stato; non una misura comparativa affidabile di velocità |
| Dipendenze runtime segnalate da npm audit | Next.js, moderata | 0 | Audit registry, non prova di sfruttabilità nell'app |
| Audit finale incluse dipendenze di sviluppo | Non rilevato prima del lavoro | 0 vulnerabilità | `npm audit`, dopo aggiornamento della catena TypeScript ESLint |
| Accessibilità finale produzione | Non misurata prima | 100 | Build standalone, Lighthouse mobile |
| Best practices produzione, prima della correzione Zod | Non misurate prima | 96 | Segnalazione CSP localizzata nella prova JIT |
| Best practices finale produzione | 96 prima del fix JIT | 100 | Build standalone finale, nessun evento CSP rilevato |

Il profilo Lighthouse usa throttling mobile simulato: RTT 150 ms, throughput
1638,4 Kbps e CPU 4×. I risultati sviluppo includono strumenti Next e non
rappresentano produzione. Nessun dato CrUX/RUM disponibile per questa prova
locale; nessuna promessa di miglioramento percentuale o di INP reale.

Il primo controllo separato della build standalone mantiene accessibilità 100,
ma best practices 96 per un evento CSP. La raccolta CDP Audits lo ha localizzato:
`script-src`, `kEvalViolation`, funzione di Zod che prova `Function("")` e poi
cattura l'eccezione per scegliere il fallback. La console non emetteva errori.
Non è un bypass della policy. Impostata `z.config({ jitless: true })` nel browser
prima di definire gli schemi condivisi, lasciando il server invariato, come
[documentato da Zod](https://zod.dev/compile#content-security-policy).
La CSP non è stata indebolita. Report precedente al fix:
`/tmp/sn-unslop-production-lighthouse.json`.

Il controllo finale dopo il fix conferma accessibilità 100 e best practices 100:
`/tmp/sn-unslop-production-final-lighthouse.json`. Sintesi persistente in
[web-unslop-2026-11-28.json](web-unslop-2026-11-28.json).

Report completi e trace temporanei: `/tmp/sn-unslop-before-lighthouse.json`,
`/tmp/sn-unslop-after-lighthouse.json`, `/tmp/sn-unslop-before-trace.json`.
Le catture sintetiche sono in `/tmp/sn-unslop-*.png` e non sono artefatti permanenti.

## Skill cercate, installate e applicate

Ricerca con `find-skills`, consultazione della directory Skills e verifica delle
fonti GitHub prima dell'installazione con `skill-installer`:

- [heydamir/unslop](https://github.com/heydamir/unslop), `skills/unslop`:
  circa 6.000 installazioni Skills e 22.884 stelle al controllo.
- [addyosmani/web-quality-skills](https://github.com/addyosmani/web-quality-skills),
  `performance` e `web-quality-audit`: circa 47.100/40.600 installazioni Skills,
  repository con 3.144 stelle al controllo.
- [getsentry/skills](https://github.com/getsentry/skills), `security-review`:
  circa 25.100 installazioni Skills, repository con 1.207 stelle al controllo.

Installazione utente in `/home/fra/.codex/skills/`; disponibili automaticamente
dal turno successivo, istruzioni lette e applicate già in questa sessione.
Usate anche le skill esistenti Impeccable e agent-browser. Nessuna dipendenza
applicativa aggiunta per Lighthouse o per le skill.

Unslop di Damir Sokolovsky ([@heydamir](https://x.com/heydamir)), CC BY 4.0.
Questa nota conserva l'attribuzione della metodologia applicata.

## Direzione e passaggi Unslop

- **Prodotto:** un social privato per condividere con i propri contatti.
- **Carattere:** sobrio, accogliente, leggibile.
- **Mondo:** carta e conversazioni, con l'identità editoriale già presente.
- **Momenti:** contenuti delle persone e storie; il colore non invade la struttura.
- **Firma:** feed cronologico con fine esplicita, azioni e selezioni riconoscibili.

Audit iniziale: slop lieve. Conservati IBM Plex, fondo carta, accento viola,
composizione e funzionalità. Nessuna nuova direzione visiva o immagine generata.

1. **Spazi:** intervalli e padding del feed regolarizzati; ridotto il vuoto fra
   storie e primo post, separazione fra post portata a 24 px.
2. **Colore:** superfici secondarie più neutre, metadati più scuri nel tema chiaro,
   hashtag e azioni leggibili; viola mantenuto per significati e azioni.
3. **Icone:** mantenuto Lucide. Rimosso il punto ornamentale del badge beta.
   Le emoji nei post e nelle reazioni sono contenuto/funzione, non decorazioni.
4. **Testi:** «Beta privata» diventa testo discreto; «Commenti» coincide con il nome
   accessibile. Nuova scorciatoia «Vai ai contenuti», tradotta anche in inglese.
5. **Tipografia:** corpo post a 14 px anche su mobile; nomi a 14 px, metadati e
   didascalie del feed a 12 px. Nessun cambio di font.
6. **Layout:** mantenuta la struttura; verificato il mobile senza overflow.
7. **Dettagli:** raggi delle card a 14 px, ruolo semantico della fine feed,
   selezione/cursore coerenti e icona locale del sito per eliminare il 404 favicon.
8. **Visual:** mantenuti contenuti e asset locali.
9. **Movimento:** mantenuto quello esistente, incluso il rispetto della riduzione
   movimento. Nessuna animazione ornamentale aggiunta.

## Traduzione e lavoro DOM

Regressione riprodotta prima del fix: in inglese un nodo dentro `data-user-copy`
aggiornato da «Esplora» a «Notifiche» diventava «Notifications». Il filtro era
applicato alla scansione dell'albero, ma non alle singole notifiche di mutazione.

Il filtro ora vale per testo, attributi e nodi inseriti, anche sotto un antenato
personale. La regressione browser copre aggiornamenti del testo, figli aggiunti
e attributi, sia desktop sia mobile. Non è una vulnerabilità XSS: è una violazione
del contratto che preserva le parole delle persone.

In italiano il provider ripristina eventuali traduzioni e non installa più il
MutationObserver globale. Sonda sul browser di produzione con 20 aggiornamenti
di testo: zero observer di traduzione installati e zero callback. Lo script di
misura è temporaneo: `/tmp/sn-language-observer-probe.mjs`. Questo dimostra la
rimozione del lavoro continuo, non un guadagno misurato di velocità complessiva.

## Revisione sicurezza mirata

- Next aggiornato da 16.4.3 a 16.4.6, ESLint config allineata. Il primo avvio si
  era fermato sull'avviso di sicurezza Next: la raccomandazione è stata risolta
  con la patch, senza disabilitare il controllo.
- Catena TypeScript ESLint aggiornata entro i vincoli esistenti: minimatch
  10.2.6 segnalato è sostituito da 11.0.9 tramite TypeScript ESLint 8.74.0.
- Rendering dei testi esaminati tramite JSX, senza HTML personale interpretato.
  I due script inline di layout sono costanti e usano nonce, non interpolazioni
  di contenuti delle persone.
- Fonti delle note validate HTTPS senza credenziali; apertura con
  `noopener noreferrer`. Nessun nuovo rilievo XSS ad alta confidenza.
- Ingresso delle scritture web con controllo Origin stretto, JSON e limiti letti
  sul corpo effettivo. Nessuna modifica a questi controlli, alla cache privata,
  ai contratti nativi o alle policy RLS.

Non esaminate configurazioni provider/auth, credenziali o contenuti dei file
`.env`. Nessun intervento cloud, deploy, invio a persone o mutazione di account
reali. I test con stub/PGlite e la demo non attestano il comportamento Supabase
distribuito. Per un audit completo restano servizi reali, configurazione
distribuita, autorizzazioni multi-account e protocollo E2EE.

## Verifiche

- `npm run lint`: passato.
- `npm run typecheck`: passato; TypeScript della build finale passato.
- `npm test`: 245 test, 17 file passati dopo gli aggiornamenti.
- `npm run build`: passato con Next 16.4.6.
- Prove lingua mirate: 4/4 passate; regressione nuova fallita prima del fix.
- Dopo la correzione JIT: build/lint e 245 test ripetuti e passati; 6/6 prove
  browser mirate lingua/CSP passate sulla nuova build standalone. La prova CSP
  raccoglie CDP Audits dall'avvio fino all'apertura del composer, senza violazioni.
- `npm run test:e2e`: 86/86 prove desktop/mobile passate sulla build standalone
  di produzione, inclusi accesso anonimo negato e CSRF respinto.
- Controllo visivo desktop e mobile chiaro/scuro; mobile a 390 px senza overflow,
  corpo post effettivo a 14 px. Scorciatoia iniziale raggiunta con Tab e visibile.
- `npm audit`: zero vulnerabilità, comprese dipendenze di sviluppo.
- `graphify update .`: completato, 2.808 nodi e 6.697 archi. Avviso preesistente
  del parser Swift su `AuthCoordinatorTests.swift`; nessun intervento iOS.

Quota residua del servizio non osservabile. Nessun commit o push eseguito.
