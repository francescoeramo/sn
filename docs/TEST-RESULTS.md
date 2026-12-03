# Risultati delle verifiche

## 3 dicembre 2026 — completamento dello sviluppo M3 iOS

Lint, typecheck, 283 test Vitest/Postgres, 129 XCTest sessione/HTTP su Linux,
3 test Swift Crypto e 15 test Python dei runner superati. Build Darwin e
build Next di produzione riuscite. Playwright desktop/mobile ha superato
88 test sul bundle standalone isolato con configurazione fittizia e
risposte intercettate. Le prove sono indipendenti da Supabase reale.

La CI ha superato test, audit, build e Playwright con dati fittizi. Il test
sulla scadenza chat verifica in SQL il legame con la busta cifrata e usa
la finestra ammessa dal server per il confronto con l’orario di creazione.
[GitHub Actions](https://github.com/francescoeramo/sn/actions/runs/47091049959).

[Contratto ed evidenze iPhone](evidence/ios-m3-chiusura-2026-12-03.md).

## 3 dicembre 2026 — notifiche, menzioni e risposte iOS

Lint, typecheck, 277 test server e Postgres locale, 127 XCTest Linux e build
Darwin superati. Le prove di questa versione su iPhone e Supabase restano aperte.
[Dettaglio](evidence/ios-notifications-2026-12-03.md).

## 2 dicembre 2026 — regressioni di sicurezza

Superati 270 test server e Postgres locale, 125 test sessione Swift, 3 test
crittografici e 53 controlli sintetici iPhone. Su `sndb` verificati RLS, grant,
bucket privato e Security Advisor. Corretto l’advisory npm di `cross-spawn`.
[Risultati e verifiche aperte](evidence/security-regression-2026-12-02.md).

## 2 dicembre 2026 — cinque incrementi della chat diretta iOS

`npm run check` ha completato lint, typecheck, 270 test server in 18 file e build
web. `bash scripts/check-ios-session.sh` ha superato 125 XCTest su Linux. Build
Darwin e installazione USB riuscite con verifica al 100%.

Su iPhone 37 controlli sintetici hanno coperto testo, ricevute, foto cifrate e
recupero dopo perdita della risposta. Due richieste d’invio hanno riusato la
stessa busta cifrata e un solo caricamento. Altri 16 controlli hanno verificato
orario, modifica della durata ed eliminazione per sé. Tema e avvio normale
ripristinati. Restano da provare il selettore foto reale, l’eliminazione per
tutti su iPhone e la chat fra due account Supabase.
[Foto e recupero](evidence/ios-direct-chat-photo-retry-2026-12-02.json) ·
[Orari, timer ed eliminazione](evidence/ios-direct-chat-management-2026-12-02.json).

## 26 novembre 2026 — relazioni native

237 test server/regole in 16 file, lint/typecheck e build web passati. Prima build
web fermata dall’avviso sicurezza delle dipendenze, ripetizione riuscita senza
aggiornamenti. 103 XCTest Linux passati; nuove regressioni per scritture
concorrenti, esiti persi, logout e ripristino di contenuti dopo revoca.
Build Darwin riuscita; 62 controlli UI relazioni e 45 di regressione profili
passati. Impostazioni e app normale ripristinate; nove catture con revisione
ship. Installer finale senza callback Verifying: non attestato come verificato,
nuovo codice osservato al runtime. Dettagli, esito dispositivo e limiti nel
[verbale relazioni](evidence/ios-relationships-2026-11-26.md).

## 26 novembre 2026 — profili degli autori iOS e ripristino rete

95 XCTest Linux e 224 test server/regole (15 file), lint e typecheck passati.
PGlite verifica privato, follow pendente/approvato/revocato e blocco per profilo
e archivio. Regressione errore tardivo dopo logout riprodotta e corretta.
Build Darwin e installazione USB finale Verifying 100%; build web riuscita al
secondo tentativo dopo avviso sicurezza dipendenze, senza aggiornamenti.
45 controlli UI sintetici iPhone passati, tema/testo/avvio normale ripristinati.
Backend Wi-Fi riavviato su 192.168.1.11; il proprietario conferma il ritorno al
funzionamento del form. Le prove sintetiche e i limiti sono nel
[verbale M3.1](evidence/ios-person-profile-2026-11-26.md).
Nessuna nuova prova VoiceOver, account multipli cloud, pubblicazione o deploy.

## 24 novembre 2026 — modifica nome e biografia iOS

220 test server/regole, 89 XCTest Linux con shim Combine, typecheck e lint passati.
Build finale Darwin riuscita; build web fermata dal controllo di sicurezza delle
dipendenze Next (exit 1). Installazione finale USB Verifying 100% con xtool 1.24.0.
Prova sintetica su iPhone: aggiornamento nome, rilettura, limite 60, conferma
scarto e chiaro/scuro; app normale e tema ripristinati. Backend Wi-Fi attivo a
`192.168.1.251:3000`; build installata allineata. Prova account reale e nuova
accessibilità manuale del form non attestate.
Il proprietario conferma audio/pausa/background/VoiceOver del player M2 esistente.
[Contratto, prove e ripresa](evidence/ios-profile-edit-2026-11-24.md).

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3 è implementata. Restano i collaudi con account reali. [Stato e verifiche](STATO-IOS.md) · [Ripresa](PROSSIMA-SESSIONE.md)
<!-- sn-ios-context:end -->

## 26 novembre 2026 — pubblicazione avanzata nativa

108 XCTest Linux con shim Combine e 245 test server/regole in 17 file passati;
lint/typecheck e build web/Darwin riusciti. Nuove prove su payload e null richiesti,
ordine/metadati, sondaggi, contatti reciproci, scritture parziali senza retry.
La regressione del contatto invitabile durante un blocco pendente è fallita prima
del fix e poi passata. Build web fermata in alcuni tentativi dal controllo delle
dipendenze Next; ripetizione finale riuscita senza aggiornare dipendenze.
UI complete: carousel 106 e collaborazione 72 controlli; poll/lost parziali.
Installazione finale Verifying 100%, impostazioni/app normale ripristinate.
Revisione recapture per evidenze a testo massimo; stop dei cicli UI richiesto
dal proprietario. Esiti effettivi nel [verbale](evidence/ios-advanced-publishing-2026-11-26.md).

## M2 finale e passaggio di consegne — 21 novembre 2026

217 test server/regole (`npm test`, 15 file) e 82 XCTest Linux
(`bash scripts/check-ios-session.sh`) superati nella verifica finale.
Build Darwin e installazione USB Verifying 100%; 52 controlli interni iPhone
superati dopo la correzione dell'importazione video, inclusi MP4 e MOV HEVC/HDR.
Run UI datati: 80 video, 28 fuori schermo, 28 foto per tema, 56 composer.
Foto e flusso video corretto confermati dal proprietario. VoiceOver, background
specifico e viewer cloud multi-account restano gate distinti.
[Verbale e limiti](evidence/ios-m2-owner-acceptance-2026-11-21.md).
I risultati sotto sono storici e non descrivono lo stato corrente.

## Consolidamento iOS — 27 ottobre 2026

Secondo i rapporti già acquisiti: 193 test nella verifica web completa, 56 XCTest
Linux, build Darwin, installazione USB verificata, 28 controlli interni iPhone e
sei controlli UI avvisi. Fonti e gate aperti sono in [STATO-IOS.md](STATO-IOS.md).
Nessuna di queste prove è rieseguita durante l'aggiornamento documentale/piano M2.
M2 non ha ancora codice, build o verbali di esecuzione.

## iOS — 24 ottobre 2026 (storico)

Storico del profilo: **30 XCTest Linux**, **13 controlli JSON Swift**, **75 test
server/regole** su native-social/native-auth/security-api/rules; typecheck e lint
mirato superati. Coperti cursore composto/data uguale, lookahead 40/41, input
incompleto, binding dell'autore all'utente verificato, MFA/bearer, archivio separato,
deduplica, errore/ripresa, logout e pubblicazione concorrente. Quest'ultimo caso è
stato riprodotto prima del fix. I test server usano stub: non certificano RLS o
PostgREST cloud. Build Darwin e installazione finale dei tre incrementi superate
(Verifying 100%, exit 0). L'utente conferma il nuovo tab Profilo funzionante su
iPhone. Log del 24 ottobre: refresh 200 in 547 ms, bootstrap 200 in 1689 ms,
profile/posts 200 in 400 ms, media 200 in 575–733 ms. Paginazione oltre 40 e
accessibilità sul telefono restano non verificate.

Incremento scritture: **26 XCTest Linux superati**, build Darwin superata. Prima
del fix, cinque assertion fallite nei casi offline, rifiuto sessione e risposta
tardiva dopo logout; dopo il fix nessun fallimento. Verificati anche mancato retry,
riuso del percorso upload e classificazione di 408/5xx come esito potenzialmente
committato. Nessuna prova di revoca sul cloud o runtime del nuovo percorso.

Incremento composer successivo: **22 XCTest Linux superati** (18 sessione e 4
bozza), con selezioni foto sostituite/rimosse e limite avviso con emoji; build
Darwin superata. Detector meccanico delle viste: nessun rilievo. Lettura media
sul device confermata dall'utente dopo riavvio backend; GET media 200 in 497–831 ms.
Nuova logica del composer ancora da collaudare su iPhone; cattura USB non riuscita
per servizio screenshotr non disponibile. Nessuna prova VoiceOver/Dynamic Type.

- `bash scripts/check-ios-session.sh`: 18 XCTest Linux superati, incluso avviso
  nel payload e nessun retry automatico dopo esito ambiguo. Shim Combine;
  non copre SwiftUI/Keychain o runner Darwin.
- `swiftc` sui modelli e `ios/ContractChecks/main.swift`: 10 controlli superati.
- `npm test -- tests/native-social.test.ts tests/native-auth.test.ts tests/security-api.test.ts`:
  30 test superati, incluso avviso normalizzato e rifiuto oltre 160 caratteri.
- ESLint di `tests/native-social.test.ts` e `git diff --check`: superati.
- `xtool dev build` e `xtool dev run --usb`: riusciti, Verifying 100%, exit 0.
- Backend Wi-Fi `192.168.1.9:3000`, bootstrap senza token dal computer: 401 in
  1,20 s. Nessuna misura media autenticata o prova della nuova build dal telefono.

L'utente conferma app aperta/accesso prima dell'installazione. Nuovo composer con
avviso e regressione prestazioni/recupero attendono prova runtime. Stato corrente
e istruzioni prevalenti in [README iOS](../ios/README.md); le sezioni sotto sono storiche.

## Stato corrente al 15 ottobre 2026

| Ambito | Evidenza acquisita | Limite |
| --- | --- | --- |
| M0 iOS | Login, sessione, rinnovo, logout/riapertura, offline e MFA confermati dall'utente | Non equivale a matrice tecnica completa o XCTest sessione eseguiti |
| M0.5 iOS | Rapporto CryptoKit recuperato via USB e verificato dal codice web: 35 controlli, tre risposte, tre dispositivi, allegato | Prova sintetica offline; non è chat UI o persistenza chiavi |
| Test crypto | Due XCTest Linux e sei test Web Crypto passati | Distinti da ios/SNTests |
| Backend | 152 test su 8 file passati dopo il vincolo MFA SQL; lint, typecheck e build verificati nelle sezioni datate | Non certificano tutto il cloud o una release pubblica |
| Supabase | 47 migrazioni su sndb; ruolo moderatore e gate aal1/aal2 verificati sul cloud | Collaudo beta completo, SMTP/Storage/restore e concorrenza ancora aperti |
| Prossimo incremento | M1: feed, profilo, post con immagine e adapter bearer delle relative API | Client attuale Login/MFA/Sessione |

Fonti: [README iOS](../ios/README.md), [procedura crypto](IOS-CRYPTO-INTEROP.md),
[rapporto iPhone](evidence/ios-crypto-interop-2026-10-15.json).
Le sezioni datate sotto sono un registro storico: i precedenti blocchi di rete,
localhost o backend in pausa non descrivono lo stato corrente. Non attribuire
alle prove successive copertura retroattiva di tutti i casi della matrice M0.


## 15 ottobre 2026 — avvisi SECURITY DEFINER e bypass MFA

- Catalogo cloud: 56 RPC SECURITY DEFINER eseguibili da authenticated; zero di
  queste accessibili ad anon; zero senza search_path fissato. Revisionati i guard
  e i percorsi condivisi di autorizzazione. Non è una certificazione di sicurezza.
- Riproduzione cloud, sola lettura e rollback: con identità dell'account dotato
  di MFA e claim aal1, private.member/admin restituivano true e moderation_accounts
  esponeva 4 account. Il controllo MFA del server SN era aggirabile via Data API.
- Test di regressione fallito prima della correzione, poi superato. Migrazione
  `20261015171422_enforce_mfa_database_access.sql` applicata a sndb: member richiede
  aal2 solo se esiste un fattore verificato. Il solo profilo attivo del chiamante
  resta disponibile prima del challenge, senza permettere modifiche al profilo.
  Session RPC e nove tabelle con policy basate solo sulla proprietà sono protette.
- Prova cloud dopo migrazione, ruolo authenticated in transazione con rollback:
  aal1 nega member/admin e moderation_accounts; resta disponibile il profilo per
  il challenge; aal2 consente moderazione. Nessun dato utente modificato dalla prova.
- `npm test`: 8 file, 152 test superati. Typecheck superato. Il test distingue
  fattori non verificati/verificati, claim assente/aal1/aal2, utenti senza MFA,
  revoca sessioni e accesso alle preferenze. Nessuna modifica ai client web/iOS;
  nuovo login su iPhone dopo questa migrazione non osservato direttamente.
- Advisor invariati: 56 avvisi sulle RPC autenticate, 16 INFO RLS senza policy
  e avviso password compromesse. Le RPC rimangono intenzionalmente eseguibili,
  con controlli interni; non rimossi i grant per azzerare il linter.
  Protezione password compromesse disponibile solo da Pro: nessun upgrade eseguito.

Data: 10 settembre 2026. Ambito: prime tre fasi del prompt aggiornato: feed, storie e chat effimera con allegati.

| Controllo           | Risultato                                        |
| ------------------- | ------------------------------------------------ |
| `npm run lint`      | Superato                                         |
| `npm run typecheck` | Superato                                         |
| `npm test`          | 45 test superati, inclusi schema e RLS su PGlite |
| `npm run build`     | Superato                                         |
| `npm run test:e2e`  | 30 test superati, desktop e mobile               |

I test browser verificano pubblicazione e persistenza nella demo, interazioni, ricerca, profilo, esportazione e messaggi. Per le storie coprono avanzamento automatico, pausa, pressione prolungata, navigazione, sequenze dello stesso autore, video e chiusura alla fine. Verificano inoltre l’assenza di conteggi pubblici dei like, il termine del feed, il rifiuto delle richieste API anonime e CSRF e la federazione chiusa.

La validazione degli allegati demo accetta immagini e video locali entro 3 MiB e respinge URL remoti e file troppo grandi. Il limite dei percorsi media lato server rimane verificato separatamente. Il video usato nei test è un breve filmato sintetico generato localmente.

Controllo visivo locale del lettore di storie completato; nessun errore rilevato dal browser durante la verifica.

Questi risultati non certificano Auth e Storage su Supabase cloud: il collaudo dedicato e il deploy del sito non sono stati eseguiti. Il protocollo E2EE non ha ricevuto un audit indipendente; le successive fasi del prompt sono ancora da implementare. Per i controlli cloud rimanenti, vedere [VERIFICA.md](VERIFICA.md).

La seconda fase aggiunge verifiche SQL sulle sei durate consentite, accesso agli audio, isolamento dai terzi e revoca dopo la scadenza. Le prove browser coprono invio di un allegato senza testo, anteprima, pulizia IndexedDB alla riapertura e blocco dell’invio senza follow reciproco.

La terza fase verifica ECDH/HKDF/AES-GCM con più browser, chiavi private non esportabili, integrità di messaggi e allegati, scadenze autenticate e rifiuto dei nuovi messaggi in chiaro. Le prove browser verificano ciphertext in IndexedDB, decifratura dopo ricaricamento e blocco dell’invio quando cambia una chiave. La funzione di consegna è testata contro chiamate di estranei e revoca l’accesso al blob nella stessa transazione. Controllo visivo della nuova chat completato senza errori browser.

Le Note della comunità sono testate nel database contro letture di estranei, proposte su post privati non accessibili, fonti non HTTPS e approvazioni senza privilegi. Il percorso browser copre proposta, stato in attesa, revisione motivata, pubblicazione della nota e conservazione del post originale dopo ricaricamento.

## 10 settembre 2026 — salvati e avvisi

- Lint e TypeScript: superati.
- Unitari e SQL PGlite: 51 test superati, incluse policy dei salvati, revoca per blocco/scadenza, isolamento dai moderatori e vincoli degli avvisi.
- Build produzione Turbopack: superata fuori sandbox dopo rinnovo della cache che conservava un errore di apertura porta.
- Audit npm: zero vulnerabilità.
- Browser: 34/36 superati al primo giro desktop/mobile. I due test delle storie avevano un'aspettativa errata sulla chiusura dopo «Salta»: corretto il test per il passaggio all'autore successivo, entrambi superati al secondo giro. Nuovi test di salvataggi e avvisi dei post riconfermati (4/4).
- Controllo visivo desktop/mobile effettuato. Il detector segnala due convenzioni preesistenti (font Arial e bordo laterale nelle note); nessun nuovo finding introdotto da queste funzioni.
- Nessuna migrazione cloud o verifica Auth/Storage remota eseguita: applicare tutte le migrazioni sul progetto SN dedicato e completare il collaudo prima degli inviti reali. Le policy seguono la documentazione [RLS di Supabase](https://supabase.com/docs/guides/database/postgres/row-level-security).

## 11 settembre 2026 — ciclo di vita della chat

- Lint senza avvisi, TypeScript e build produzione: superati.
- 56 test unitari, crittografici e SQL PGlite superati. Nuove prove: scadenza nulla, impostazioni condivise, revisione autenticata, limite 30 minuti, lettura che impedisce la modifica, ricevute obsolete, eliminazione personale/globale e retry dopo consegna solo dispositivo.
- 38 test Playwright desktop/mobile superati: include chat ordinaria, modifica, due cancellazioni, modalità temporanea, allegati e regressioni dei flussi precedenti.
- Audit dipendenze di produzione: zero vulnerabilità.
- Controllo visivo desktop 1440 px e mobile 412 px: nessun overflow orizzontale. Conversazione più leggibile, impostazioni separate dal composer e stati con etichette accessibili. Screenshot locali in `artifacts/chat-lifecycle-desktop.png` e `artifacts/chat-lifecycle-mobile.png`.
- Detector Impeccable: due rilievi preesistenti (Arial e bordo laterale delle note); nessun nuovo rilievo sulla chat.
- Non eseguiti: migrazione cloud, Auth/Storage remoti, concorrenza su connessioni Postgres separate. Applicare la migrazione `20260911085314_chat_lifecycle.sql` sul progetto SN dedicato prima di usare queste API con utenti reali. I test SQL seriali verificano ordine degli eventi e revisioni obsolete, non sostituiscono il collaudo distribuito.

## 11 settembre 2026 — recupero account

- Lint, TypeScript e build produzione superati.
- 17 test mirati sulle regole superati, inclusa la corrispondenza delle due password.
- Pagina del link assente o scaduto verificata in Playwright su desktop e mobile: 2 test superati.
- La suite completa resta affidata alla CI del commit. Il flusso email, la notifica di cambio password e la revoca tra due browser richiedono il progetto Supabase dedicato con SMTP configurato.

## 11 settembre 2026 — registro di moderazione

- Lint e TypeScript superati; build produzione completata.
- 53 test mirati TypeScript e SQL superati. Le prove verificano scrittura atomica del registro per note e rimozioni, invisibilità ai membri e impossibilità di aggiornare direttamente lo stato delle segnalazioni.
- Il percorso di revisione delle note, incluso il nuovo registro, è passato in Playwright su desktop e mobile.
- Migrazione locale verificata con PGlite; applicazione e collaudo sul progetto cloud ancora necessari.

## 11 settembre 2026 — ricerca full-text

- Lint, TypeScript e build produzione superati.
- 36 test SQL mirati superati. La prova verifica presenza dell’indice GIN, risultato per un follower autorizzato e nessun risultato per un estraneo.
- La query usa `websearch` con dizionario italiano e restituisce una lista vuota per ricerche vuote. Migrazione cloud ancora da applicare.

## 11 settembre 2026 — backup e ripristino

- Lint, TypeScript e build produzione superati.
- Due test mirati verificano la guida del comando e il rifiuto di destinazioni relative o interne al repository.
- Non è stato eseguito un dump remoto: servono la connessione del progetto SN e una chiave GPG dedicata. La prima prova di ripristino e la copia separata degli oggetti Storage restano attività operative.

## 20 settembre 2026 — reazioni federate e blocklist

- Lint e TypeScript superati; 99 test unitari e SQL PGlite superati.
- L’inbox registra `Like`, `Undo` e `Reject` firmati senza creare profili locali né mescolare i like remoti con quelli della community.
- La blocklist delle istanze viene controllata prima e dopo la risoluzione DNS ed è interrogabile soltanto dal service role.
- La build Turbopack non è arrivata alla compilazione: l’host ha negato l’apertura della porta interna usata dal loader CSS. Il tentativo Webpack si è fermato leggendo l’output `tsc --showConfig`; il typecheck diretto passa. Questi due errori di ambiente non sostituiscono una build riuscita in CI.
- Migrazione non applicata al progetto cloud e interoperabilità con Mastodon o Pixelfed non collaudata. Il worker delle consegne resta disattivato.

## 21 settembre 2026 — oggetti e chiavi remote

- Lint e TypeScript superati; 71 test mirati unitari e SQL PGlite superati. La suite completa conta 104 test superati.
- L’inbox accetta Note incorporate con `Create`, ne applica la sostituzione completa con `Update` e cancella il contenuto con `Delete`. I test coprono deduplicazione, attribuzione e origin, destinatario, tombstone e isolamento dal ruolo `authenticated`.
- La cache delle chiavi remote è privata, scade dopo sei ore e consente un solo recupero dopo il fallimento di una firma verificata con una chiave memorizzata.
- Il recupero del documento dell’attore e il worker delle consegne usano l’indirizzo pubblico già verificato per la connessione HTTPS, senza una seconda risoluzione DNS.
- Il limite di 120 attività l’ora per attore remoto e destinatario locale viene applicato nel database dopo la deduplicazione; i retry della stessa attività restano idempotenti.
- Le Note remote sono convertite da HTML a testo inerte, ordinate insieme ai post locali e mostrate con origine e limiti delle interazioni. La demo è stata verificata a 1440 × 1000 e 390 × 844 senza overflow o error overlay. Axe non rileva violazioni WCAG A/AA; restano due controlli di contrasto inconcludenti su glifi decorativi. Il detector Impeccable non segnala problemi nei file modificati.
- Playwright: 47 test su 50 sono passati nel primo giro contro il server di sviluppo. Due test delle notifiche esponevano una corsa nell’apertura di IndexedDB, corretta aspettando il caricamento della piazza. Il test mobile delle Note era coperto dal toolbar di sviluppo di Next; l’invocazione diretta dello stesso pulsante ha confermato il flusso. I percorsi falliti sono poi passati su entrambe le viewport.

## 22 settembre 2026 — moderazione dei contenuti federati

- Lint completo superato; build di produzione con webpack superata; 106 test unitari e SQL PGlite e 52 test Playwright desktop/mobile superati.
- Il test SQL verifica che si possa segnalare soltanto una Nota ricevuta, impedisce i duplicati, limita la decisione ai moderatori e registra chi ha nascosto l’oggetto. Una rimozione locale resta distinta dal `Delete` federato.
- Restano da eseguire il collaudo tra server, l’applicazione della migrazione sul progetto cloud dedicato e la verifica delle consegne del worker. La build Turbopack non può aprire la porta interna del loader CSS su questo host; la build webpack completa compilazione, TypeScript e generazione delle pagine.

## 22 settembre 2026 — backup degli oggetti Storage

- Lint, TypeScript e build webpack superati; la suite unitaria e SQL conta 109 test superati.
- Il backup include il bucket privato `media` nello stesso archivio GPG dei dump, con checksum per file, conteggio e dimensione nel manifesto.
- I test coprono nomi oggetto ostili, codifica degli URL, cartelle, autenticazione delle richieste e scrittura dei file senza credenziali. La prova con un progetto Supabase reale e il primo ripristino trimestrale restano operazioni da eseguire sull’infrastruttura dedicata.

## 22 settembre 2026 — moderazione delle istanze federate

- Lint, TypeScript, 109 test unitari/SQL e build webpack superati. Il flusso browser di federazione e moderazione passa su desktop e mobile senza errori JavaScript.
- Hostname normalizzato, motivazione obbligatoria, blocco e sblocco sono limitati ai moderatori. Ogni decisione entra nel registro; recupero chiavi e consegne continuano a usare la stessa blocklist privata.
- Il detector Impeccable non segnala problemi nei file modificati. Restano il collaudo con server federati reali e la valutazione operativa delle regole di blocco prima dell’apertura.

## 24 settembre 2026 — gestione delle cerchie

- Lint e TypeScript superati; 77 test mirati di regole e database superati.
- Le prove SQL coprono rinomina, promozione e revoca del ruolo admin, rimozione di un membro, sondaggi privati, revoca immediata dell’accesso e cancellazione senza rendere pubblici i post della cerchia.
- Sei test Playwright superati su desktop e mobile: mini-feed separato dalla piazza, gestione dei membri, rinomina persistente e pubblicazione dal composer verso la cerchia scelta.
- L’export personale include cerchie, membership e collegamenti ai post. La cancellazione rimuove inviti e contenuti esclusivi; un post destinato anche ad altre cerchie resta visibile soltanto in quelle cerchie.
- Il detector Impeccable non segnala problemi nei quattro file UI modificati. Il controllo visivo a 1440 × 960 e 390 × 844 non mostra overflow; il composer lungo scorre all’interno del dialogo.
- La migrazione non è stata applicata al progetto Supabase cloud. La build resta bloccata su questo host dai limiti già documentati di Turbopack e dal parsing di `tsc --showConfig` nel percorso Webpack.

## 25 settembre 2026 — immagini delle cerchie

- Le immagini facoltative sono disponibili nella creazione e modifica delle cerchie, con fallback alle iniziali.
- L’accesso Storage segue l’appartenenza alla cerchia; i file in uso sono esclusi dalla pulizia automatica.
- TypeScript, lint, 110 test unitari/SQL e build Webpack superati. Il flusso browser di modifica e persistenza passa su desktop e mobile.
- Il detector Impeccable non segnala problemi nei file UI modificati. Resta da applicare e collaudare la migrazione sul progetto Supabase dedicato.

## 25 settembre 2026 — prima versione degli eventi

- Creazione per follower approvati o cerchia, luogo testuale, intervallo, capienza e risposte idempotenti implementati in demo, API e migrazione locale.
- Commenti, aggiornamenti dell’organizzatore, annullamento e relative notifiche rispettano la visibilità dell’evento.
- I test SQL coprono isolamento, capienza, risposte ripetute, ruoli e notifiche. Il percorso browser passa su desktop e mobile con persistenza IndexedDB.
- Restano modifica dei dettagli, album collaborativo dopo l’inizio e collaudo cloud.

## 25 settembre 2026 — dettagli degli eventi e album collaborativo

- La modifica dei dettagli è riservata all’organizzatore; le variazioni sostanziali di data, fine o luogo generano una sola notifica per chi ha risposto «Partecipo» o «Forse». La capienza non può scendere sotto i partecipanti confermati e non è possibile spostare l’inizio nel passato.
- L’album (`event_photos`) si apre solo dopo l’inizio: possono aggiungere foto l’organizzatore e chi ha confermato la partecipazione; autore e organizzatore possono rimuoverle. I media seguono le stesse quote e la stessa pulizia di post, messaggi e immagini delle cerchie.
- L’export personale include `event_photos`; la cancellazione resta gestita dalle catene esistenti su `events` e `media_assets`.
- TypeScript, lint mirato, 112 test unitari/SQL e build Webpack superati. Il nuovo test SQL verifica permessi, album chiuso prima dell’inizio e dopo la mancata conferma, isolamento tra utenti e pulizia Storage. Il percorso browser passa su desktop e mobile con persistenza IndexedDB.
- La migrazione `20260925180000_event_details_and_album.sql` non è stata applicata al progetto Supabase cloud.

## 26 settembre 2026 — sezioni 6–9 in locale

- **Digest scelto dall’utente** (`digest_preferences`, `digest_sources`, `digest_deliveries`): spento di default, frequenza, fascia, fuso e canale scelti, email con consenso separato, massimo cinque elementi con motivo spiegabile e rigenerazione idempotente per periodo. Le reazioni sono private e non esiste alcuna cronologia delle aperture.
- **Post collaborativi e album condivisi** (`collaborative_posts`, `collaborators`, `album_items`): inviti tra contatti reciproci con accettazione, permessi revocabili dall’autore, chiusura dell’album e contributi bloccati dopo rimozione o chiusura. Le funzioni di disponibilità e pulizia dei media includono ora `album_items`, quindi un file in uso non viene ripulito.
- **Conversazioni più espressive** (`reactions`, `comment_replies` tramite `comments.parent_id/quote`, `mentions`, `mention_preferences`, `shares`): reazioni private come i salvati, risposte con citazione dello stesso post, menzioni con preferenza del destinatario che rispetta blocchi e visibilità, condivisioni interne senza copia pubblica né contatori.
- **Scoperta intenzionale** (`explore_preferences`, `product_metrics_daily`): sezioni Esplora spiegate e nascondibili (contatti seguiti da contatti reciproci, hashtag); metriche aggregate senza `user_id`, leggibili solo dai moderatori e calcolate dal job di manutenzione.
- Verifiche locali: `npm run typecheck` superato, lint mirato pulito sui file toccati, **124 test unitari/SQL** superati (PGlite carica le quattro nuove migrazioni), `npm run build` (Turbopack) superato, `npm audit --omit=dev` senza vulnerabilità. I nuovi percorsi Playwright (digest, collaborazioni, espressioni, esplora) passano su desktop e mobile.
- Difetti preesistenti individuati e corretti in un commit separato: `combinedFeed` ordinava feed locale e Note federate solo per data, così la Nota remota più recente precedeva i post locali e i test `feed calmo`, `note della comunità`, `salvati` e `federazione` (mobile) fallivano già su `HEAD`. Ora il feed locale resta cronologico e le Note del Fediverso seguono in blocco. Aggiornate anche le due asserzioni che davano per primo il vecchio post della cerchia. La suite Playwright completa passa: **70/70** su desktop e mobile con build di produzione (senza overlay di sviluppo).
- Le quattro migrazioni (`20260926120000_user_digest.sql`, `20260926130000_collaborative_posts.sql`, `20260926140000_expressiveness.sql`, `20260926150000_intentional_discovery.sql`) non sono state applicate al progetto Supabase cloud. Il canale email del digest resta non operativo: manca un provider di invio, quindi nell’attesa si usa solo `in_app`.

## 2 ottobre 2026 — visualizzazioni e ordine delle storie

- Le storie registrano una sola visualizzazione per persona; l’autore vede conteggio, identità e orario, mentre terzi e anonimi non possono leggere il pubblico. La migrazione RLS impedisce spoofing, auto-visualizzazioni e accesso a storie scadute o non visibili.
- Dopo il caricamento effettivo del media, l’anello passa da viola a grigio e l’autore viene spostato in coda quando tutte le sue storie attive sono state viste. Con più storie viene aperta per prima la più vecchia non vista.
- Lint, TypeScript e build Webpack di produzione superati; **135/135 test unitari e SQL** e **78/78 test Playwright desktop/mobile** superati.
- La roadmap è stata riallineata allo stato reale: sezioni 6–9 già complete localmente, ancora da collaudare sul progetto Supabase dedicato. La migrazione `20261002140006_story_views.sql` è stata applicata al progetto SN `sndb` in `eu-west-1` e verificata nello storico remoto.


## Build iOS su Linux, 15 ottobre 2026

Comando: `cd ios && xtool dev build`. Esito: exit 0, `Build complete! (9.21 secs)`,
bundle generato in `ios/xtool/SN.app`. Swift 6.4.1, SDK `darwin`, xtool commit
`f0a1f90efdbb0dc023e276ff529da92618da7a87`.

Il primo tentativo nel sandbox si è bloccato dopo un errore CFSocket; interrotto e
ripetuto fuori dal sandbox con successo. Non sono state necessarie modifiche Swift.
`xtool devices --usb --no-wait` non ha elencato iPhone. Firma/installazione, interazioni,
rete, matrice M0 e test XCTest non eseguiti in questa verifica.


## Configurazione OpenCode, 15 ottobre 2026

Profilo locale e template `docs/agents/opencode.sn.json` validati con lo schema ufficiale.
`opencode debug config` conferma agente predefinito `sn_ios`, prompt risolto, deleghe
bloccate e parametri del modello. La skill `sn-ios-xtool` supera `quick_validate.py`.
Una prova CLI OpenCode 2.0.29 contro un server locale finto termina con exit 0 e conferma
l'invio di `thinking: {type: enabled}` e `reasoning_effort: high`. Nessuna chiamata ai
provider AI per questa prova; una seconda esecuzione conferma `reasoning_effort: low`
selezionando la variante low. Nessuna misura della qualità di DeepSeek su SN.


## Prima esecuzione su iPhone, 15 ottobre 2026

Incremento M0: portare il client compilato dall'`app` alla **esecuzione sul dispositivo**.

- `xtool devices --usb --no-wait` elenca l'iPhone (`iPhone di Fra`, udid `00008150-…`,
  iOS 27.0.1, iPhone18,1): rispetto alla sessione precedente la USB è riconosciuta.
- `cd ios && xtool dev build`: exit 0, `Build complete!`, bundle in `ios/xtool/SN.app`.
- `xtool dev run --usb`: exit 0. Fasi `Provisioning`, `Signing`, `Packaging`,
  `Connecting`, `Installing`, `Verifying` tutte al 100%. Bundle installato
  `XTL-K6YFCD7D39.it.sn.app`.
- Avvio: `xtool launch` non funziona su iOS 17+ (`DebugserverClient.Error.unknown`;
  libimobiledevice non supporta il debugserver RemoteXPC), quindi l'app è stata aperta
  toccando l'icona. **Esito osservato: l'app mostra la schermata Accedi.**
- Rete M0 non verificata: il telefono era su una rete diversa da quella del computer e
  non raggiungeva `http://<IP LAN>:3000`. Il log del server di prova non ha ricevuto
  nessuna richiesta dall'app: l'errore mostrato nel login è di trasporto, non di
  protocollo. La riga `POST /api/native/auth/login` presente nel log è della prova locale
  con `curl`, non del dispositivo.
- `SNApiBaseURL` è stato puntato all'IP LAN del computer con la relativa eccezione ATS
  (obbligatoria da iOS 17 per gli IP). La configurazione corrente resta
  `http://192.168.1.9:3000`; il riferimento storico al ritorno a localhost è superato.
- Login, MFA, refresh, logout, `GET /api/bootstrap`, matrice §4.11 e test XCTest restano
  non eseguiti.

## Aggiornamento 15 ottobre 2026 — feedback sessione nativa e Supabase

- Letto `/home/fra/Documents/check1M0.md`; le indicazioni su backend in pausa
  descrivono un blocco precedente. `sndb` ora è `ACTIVE_HEALTHY`, account di prova
  non sospeso e ultimo login registrato in Auth.
- Tutte le 44 migrazioni applicative presenti sul cloud. Applicata la migrazione
  aggiuntiva `restrict_rls_auto_enable_execution`: `anon` e `authenticated` senza
  EXECUTE sulla funzione event-trigger interna, trigger ancora attivo (1), zero
  tabelle pubbliche senza RLS. Advisor anonimo risolto. Restano avvisi sulle RPC
  privilegiate intenzionalmente autenticate e sulla protezione password compromesse.
- Corretto il feedback di `Verifica sessione`: avanzamento, orario dopo bootstrap,
  eliminazione errori precedenti e scarto delle risposte dopo cambio di sessione.
- `xtool dev build`: riuscito. `xtool dev run --usb`: firma e installazione verificate
  al 100%. Avvio manuale e feedback visivo della nuova build non ancora osservati.
- Aggiunti due XCTest per successo dopo errore e fallimento dopo successo.
  `swift test --swift-sdk darwin` non avvia il runner: SDK con più target;
  il tentativo con triple iOS 17 non trova un SDK corrispondente. Non dichiarati eseguiti.
- Feed e navigazione social non presenti: questa build implementa M0, non M1.
- Test backend mirati: `npm test -- tests/database.test.ts tests/native-auth.test.ts`,
  2 file e 75 test superati, comprese le migrazioni SQL aggiornate.

## 15 ottobre 2026 — ban temporanei e permanenti

- Opzioni web: 3 giorni, 1 mese, 6 mesi, 1 anno, permanente. Date di scadenza
  visibili nell'elenco account e nel registro delle decisioni. Demo e traduzioni
  inglesi aggiornate. Ripristino anticipato conservato.
- Migrazione `20261015170711_timed_account_bans.sql` applicata a Supabase `sndb`.
  Preservati i vecchi ban permanenti e il contratto RPC a tre argomenti.
  Scadenza governata da RLS a ogni richiesta, senza job. Nessun utente reale bannato
  per le prove: i test di ban e scadenza sono eseguiti nel database PGlite.
- Cloud: RPC non eseguibile da anon; authenticated non può aggiornare banned_until.
  Verifica transazionale con ruolo authenticated di francescoeramo: moderatore=true,
  elenco di 4 account leggibile. Advisor: nuovo avviso atteso sulla RPC SECURITY
  DEFINER autenticata, con controlli interni di ruolo, identità e motivo; nessuna
  nuova esposizione anonima. Gli altri avvisi preesistenti restano invariati.
- `npm test`: 8 file, 151 test superati. Copertura nuova: tutte le durate, audit,
  divieto di autoassegnazione/scadenza, blocco letture e scritture con sessione
  esistente, scadenza senza cron, revoca anticipata, compatibilità vecchi client,
  clamp dei mesi e degli anni bisestili nella demo.
- TypeScript, ESLint e build di produzione riusciti. Detector Impeccable: nessuna
  segnalazione. Test browser sulla build di produzione: flusso moderazione su
  desktop e mobile, ban temporaneo e permanente, motivazione e ripristino.
  I tentativi sul server dev preesistente non completavano il caricamento;
  la verifica usa la build standalone isolata sulla porta 3100.
- L'utente ha inoltre confermato il funzionamento della verifica sessione, rinnovo,
  logout/riapertura, recupero offline e MFA nell'app iPhone M0. Sono prove riferite
  dall'utente, distinte dagli XCTest (runner ancora non eseguito).

## 15 ottobre 2026 — implementazione iOS M0.5

- Aggiunto modulo Swift del protocollo E2EE 1:1 v1 e verifica offline bidirezionale
  usando `lib/crypto/chat.ts` originale. Nessun endpoint nuovo, nessuna modifica
  cloud, nessun messaggio reale inviato, nessun token o chiave reale esportato.
- `swift test --package-path ios/ChatCrypto`: 2 XCTest crypto Linux superati.
  Runner interno: 35 verifiche su tre vettori; report Linux verificato dal codice
  Web Crypto con tre destinatari/dispositivi per risposta e allegato binario.
- `npm test -- tests/crypto.test.ts`: 6 test superati.
- `xtool dev build`: riuscito con CryptoKit iOS, senza compilare il backend Crypto
  Linux per il dispositivo. `xtool dev run --usb`: firma e installazione al 100%.
- La prova hardware richiede apertura manuale di SN e verifica del report
  `Documents/crypto-interop-report.json` con piattaforma `ios-cryptokit`.
  Report recuperato via USB e verificato: piattaforma ios-cryptokit, 35 controlli,
  tre risposte corrette su tre dispositivi e allegati decifrati dal codice web.
  M0.5 completata su iPhone reale. Evidenza senza dati reali o chiavi private utente:
  `docs/evidence/ios-crypto-interop-2026-10-15.json`.
- Il nuovo runner Linux testa il modulo crypto, non i precedenti XCTest SwiftUI/
  AuthCoordinator. I lockfile SwiftPM fissano la dipendenza Linux e le transitive.

## 15 ottobre 2026 — allineamento documentazione e OpenCode

Allineati stato operativo, roadmap, contratto nativo, istruzioni agenti, skill iOS,
template e profilo OpenCode attivo. Aggiornati anche check1M0.md (marcato storico)
e la sezione SN della guida OpencodeDeepseekFunc.md in Documents, con copie precedenti
in /tmp. Nessun codice applicativo o servizio cloud modificato da questo allineamento.

Verificati: collegamenti locali in 17 documenti, JSON attivo uguale al template,
47 migrazioni presenti, validatore skill, debug config/debug agents OpenCode e
riproduzione del rapporto CryptoKit conservato. Nessuna chiamata ai provider e
nessuna nuova build richiesta per questi soli aggiornamenti di documentazione.


## Collaudo automatizzato M1 — 24 ottobre 2026, passaggio finale

Rapporto corrente: [IOS-M1-VERIFICA.md](IOS-M1-VERIFICA.md) (dal README iOS:
`../docs/IOS-M1-VERIFICA.md`). 32 XCTest Linux con APIClient/URLSession reali e
trasporto sintetico, 15 controlli modelli e 77 test server/regole superati;
typecheck/lint e build Darwin superati. Prova interna su iPhone: 18 controlli
superati, incluso Keychain separato e ridimensionamento foto. Prova SwiftUI con
HID: feed e profilo 40 → 80 → 85, pulsanti e fine esplicita verificati. Nessun
post di test inserito nel cloud. Timeout del backend reale: sessione conservata e
recupero senza rilancio, con campione stabile successivo alla transizione.

Trovato e corretto un difetto reale: timestamp uguali al confine della pagina
facevano saltare 45 post su 85 nel feed. Ora bootstrap/posts aggiungono
`nextPostId`, iOS invia `before` + `post_id`, ordinamento e confronto data/UUID;
il contratto web a sola data rimane accettato. Nessuna migrazione o modifica cloud.

Aumentato il contrasto di metadati e contatori usando il colore primario di
sistema, preservando layout e stili tipografici. Build finale installata e
verificata al 100%; composer aperto via HID e ispezionato sul telefono. Restano
aperti: nuovo audit dopo l'ultima correzione del contrasto (i precedenti audit
validi riportano rilievi, alcuni incoerenti con i pixel della schermata), prova
rapida del picker nativo e ascolto VoiceOver completo. Non dichiarare M1
integralmente collaudata o iniziare M2 come se tutti i gate fossero chiusi.

Automazione: `scripts/check-ios-m1-device.py`, modalità solo DEBUG
`SN_M1_UI_FIXTURE=1` e `SN_RUN_M1_CHECKS=1`; dati locali, token in memoria e
preferenze isolate. Il runner controlla il segnale di collaudo prima/dopo audit e
prima di salvare screenshot. Campioni di altre app scartati ed eliminati; nessun
contenuto personale nei rapporti versionati. Durante la sessione usbmuxd è
terminato con SIGABRT/invalid pointer ed è stato riavviato; nessun cambio toolchain.
Rete e backend: servizio utente `sn-ios-dev` attivo a `192.168.1.9:3000`.
A fine prove ripristinati tema scuro, dimensione testo iniziale e avvio normale
senza flag di test; non reinstallare né ripetere crypto M0.5.
