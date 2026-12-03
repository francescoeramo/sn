# Architettura e lavoro ancora necessario

## Checkpoint corrente — 26 novembre 2026

Profili/relazioni e pubblicazione avanzata implementati.
[Stato e prossimo incremento](STATO-IOS.md) ·
[Contratto e prove](evidence/ios-advanced-publishing-2026-11-26.md).
I verbali datati precedenti conservano le prove storiche.

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3 è implementata. Restano i collaudi con account reali. [Stato e verifiche](STATO-IOS.md) · [Ripresa](PROSSIMA-SESSIONE.md)
<!-- sn-ios-context:end -->

La chat diretta iOS usa `GET/POST /api/native/chat/thread` per i messaggi
sincronizzati, `POST /api/native/chat/receipts` per le ricevute di lettura,
`POST /api/native/chat/settings` per la durata e `POST /api/native/chat/delete`
per l’eliminazione. Il bearer identifica il chiamante, le rotte richiedono un
contatto reciproco e il database applica i permessi della conversazione.
Le foto raggiungono `/api/native/upload` come byte cifrati con scope
`encrypted-chat`. Il tentativo esplicito dopo un esito incerto riusa ID, busta
e riferimento al media. [Stato iOS e verifiche](STATO-IOS.md).


## Confini

`components/` contiene l’interfaccia React. `lib/core/` contiene tipi, regole e identità indipendenti da Next.js, riutilizzabili nei contratti API del client SwiftUI. `lib/client/` gestisce demo e preparazione media. `lib/server/` gestisce sessioni e query Supabase. Le API web usano cookie HttpOnly; l’app nativa usa un adapter di autenticazione con bearer token (`lib/server/auth.ts`), mantenendo le stesse regole di dominio e le stesse RLS.

Non serve ancora un monorepo. Non ci sono dipendenze da Vercel KV, Blob, code a pagamento o servizi di rendering immagini a consumo. Auth e Storage sono Supabase; Postgres conserva contenuti, relazioni, quote e policy. Le chiavi privilegiate servono solo a cancellazione account e manutenzione, dopo controlli separati. Le operazioni social usano il token dell’utente e RLS.

## Sicurezza e confini dei test

Le policy SQL negano accesso anonimo alla community. I profili privati richiedono follow approvato. I blocchi interrompono i follow e impediscono nuovi messaggi. Le credenziali di invito sono validate dal trigger di creazione Auth e rimosse dai metadati. Il limite iscritti è protetto da un lock sul record impostazioni; quello degli upload da prenotazioni che contano anche i tentativi incompleti.

Le colonne privilegiate e i timestamp non sono modificabili dal ruolo `authenticated`. I messaggi richiedono follow reciproco. Le notifiche sono generate da trigger e non inseribili dal client. Gli endpoint di scrittura controllano Origin, formato e dimensione effettiva del corpo. CSP usa nonce; i dati autenticati non sono memorizzabili in cache pubbliche. Supabase Auth applica i propri limiti al login; i trigger limitano le scritture social riuscite. Il tempo minimo della risposta di login riduce differenze banali ma non costituisce una garanzia matematica contro ogni analisi temporale di rete.

PGlite esegue il vero motore Postgres e verifica schema, trigger e RLS con ruoli distinti. Gli schemi Auth e Storage nel test sono riproduzioni minime: non verificano GoTrue, API Storage, email, proxy del provider o concorrenza tra connessioni. Prima del deploy servono i test reali descritti in VERIFICA.md.

La durata massima video è controllata nel browser. Il server verifica dimensione e firma del contenitore, ma non esegue ffprobe/antivirus né certifica la durata dei file inviati via API. Per la beta su invito il limite di byte protegge la quota; prima di aprire a sconosciuti va introdotta una pipeline media con decodifica e convalida in isolamento. La ricodifica browser dipende da MediaRecorder/captureStream; se non disponibile, si accettano solo file già entro 3 MiB.

## Bootstrap M1 nativo — 27 ottobre 2026

`GET /api/native/bootstrap` richiede bearer verificato/MFA e usa
`lib/server/native-feed.ts`: tre query RLS del chiamante, con colonne
esplicite per profili, post/media/cerchie e follow propri. Restituisce soltanto
`user_id, me, profiles, posts, follows, nextCursor, nextPostId`.
Nessuna lettura di chat, notifiche, moderazione, eventi o federazione;
nessun client amministrativo. Il bootstrap web e le sue modalità cookie/bearer
restano disponibili senza modifiche. Il client Swift aggiorna solo il percorso;
modelli, paginazione, epoch e compatibilità dei token non cambiano.
Installato e osservato 200 dal telefono; nessun benchmark comparativo.
Dettagli correnti e gate aperti: `ios/README.md`.

## App nativa: adapter bearer (M0, lato server)

**Aggiornamento M1 al 24 ottobre 2026:** feed/media accettano bearer e le scritture
ristrette `native/post`/`native/upload` riusano dominio, RLS e quote. Il nuovo
`GET /api/profile/posts` legge soltanto l'archivio ordinario del chiamante (nessun
parametro autore): identità verificata/MFA, post non scaduti, anti-join sulle
cerchie, 40 risultati più lookahead, ordine `created_at desc,id desc`. Cursore
`{ created_at, post_id }`, query `before` + `post_id`, validati insieme; nessun
offset, cache pubblica o client amministrativo. Il percorso cookie web è
preservato, un Authorization invalido non lo può selezionare. Il client iOS usa
stato/cursore separati dal feed e scarta esiti di epoch precedenti. Nessuna
migrazione nuova; i paragrafi M0/M0.5 sotto descrivono il precedente perimetro.

Il percorso nativo è un client delle API SN; server e database restano invariati. L’autenticazione è **server-mediated**: l’app invia email e password al server, il server parla con Supabase e restituisce i token; nessuna chiave privilegiata lascia il server.

- Endpoint dedicati, in `app/api/[...path]/route.ts`, selezionati dal **percorso** e non da header del client (niente fiducia in `X-SN-Client`): `native/auth/login`, `native/auth/refresh`, `native/auth/logout`, `native/auth/mfa`. Allowlist esplicita, default-deny.
- I quattro endpoint sono esenti dall’`Origin` richiesto ai POST web (non usano credenziali ambientali), **non** leggono né scrivono cookie e non emettono header CORS; `Cache-Control: private, no-store`. Il rate limit del login (HMAC su email + `SUPABASE_SECRET_KEY`) è invariato.
- `GET /api/bootstrap` accetta il bearer: `Authorization` assente → percorso cookie invariato; bearer presente ma non valido → `401`, senza fallback ai cookie; bearer aal1 con MFA attiva → `403` finché non si verifica il codice.
- MFA, logout e refresh usano GoTrue REST con il bearer (`lib/server/auth.ts`), senza `setSession`. `lib/server/supabase.ts` espone `tokenDatabase(token)` per le query RLS come utente e `identityFrom(request)` per la verifica del token.
- Gli errori nativi hanno un `code` stabile (`session_invalid`, `refresh_invalid`, `auth_unavailable`, `mfa_required`, `mfa_invalid`, `mfa_unavailable`, `logout_failed`) oltre al messaggio localizzabile. I `code` sono per ora limitati ai percorsi `native/auth/*`.
- Ambito logout M0: sessione corrente (`scope=local`), idempotente. App Attest resta una difesa futura.

## API native M3

Le letture dei blocchi, contatti reciproci, condivisioni e destinazioni
delle notifiche sono separate dal bootstrap. Le righe di blocco riportano
soltanto l’UUID già leggibile dal proprietario del blocco. Le condivisioni
riusano `shareInput`, l’identità bearer e la mutazione web. Le pagine
verificano RLS del mittente e del contenuto di origine e risolvono i
commenti al post visibile. Nessun dato del gruppo viene caricato senza
membership attuale. [Contratto M3](evidence/ios-m3-chiusura-2026-12-03.md).

## Client iOS e prova crittografica (15 ottobre 2026)

Client SwiftUI in `ios/`, SwiftPM + xtool su Linux. M0 funzionale confermata
dall'utente; M0.5 completata su iPhone reale con rapporto CryptoKit verificato
dal codice Web Crypto esistente. `ios/ChatCrypto` implementa il protocollo 1:1 v1:
P-256, HKDF-SHA-256, AES-GCM, JWK, impronte, revisioni, scadenza e allegati.
La prova usa esclusivamente chiavi sintetiche pubbliche e nessuna chat reale.
Procedura ed evidenza: `docs/IOS-CRYPTO-INTEROP.md`.

M1 ha aggiunto feed, profilo, foto e adapter bearer mirati, come nei consolidamenti
sopra. Il nuovo perimetro pianificato è M2 storie: [contratto proposto](PIANO-IOS-M2.md).
Le letture storie saranno indipendenti dal bootstrap M1; nessun bypass delle
protezioni web o uso del client amministrativo per operazioni utente. Le chiavi crypto persistenti e la registrazione dispositivi appartengono
alla successiva integrazione chat, non sono implementate dalla sola prova M0.5.

Supabase applica ora MFA anche in SQL: `private.member()` richiede aal2 se il
chiamante ha un fattore verificato; il solo profilo attivo proprio resta leggibile
per consentire il challenge. I ban temporanei usano `banned_until`, quelli
permanenti conservano `disabled`; la scadenza è valutata dalle RLS senza cron.
I 56 warning sulle RPC autenticate intenzionali restano visibili e non equivalgono
a una certificazione di sicurezza. La checklist cloud completa è ancora aperta.

## Federazione: trasporto locale in anteprima

Gli UUID `actor_key` e `activity_key` permettono URI stabili indipendenti dal nome utente. In sviluppo, `FEDERATION_DISCOVERY_PREVIEW=true` abilita WebFinger, Actor, outbox, Note/Create e l’inbox dei profili pubblici e attivi che hanno dato un consenso separato. Rendere privato il profilo revoca il consenso. `/users/:username` è un alias leggibile; l’ID canonico dell’attore resta `/ap/actors/:actor_key`. Note e Create usano l’`activity_key` stabile del post su percorsi distinti. La variabile è ignorata in produzione.

Senza questa anteprima, `/.well-known/webfinger` e `/ap/*` rispondono **503**. L’anteprima non espone storie, account privati, account disabilitati o post che contengono soltanto media. Foto e video allegati ai post testuali passano da `/ap/media/:activity_key`: il server ricontrolla profilo, opt-in e post prima di leggere il file dal bucket privato, senza esporne il percorso. Le collezioni `followers` e `following` restano vuote e non rivelano il grafo sociale locale.

Ogni attore federato ha una coppia RSA. Il database conserva la chiave privata cifrata con AES-256-GCM e `FEDERATION_KEY_SECRET`; l’Actor pubblica solo la chiave pubblica. L’inbox accetta `Follow`, `Like`, `Reject`, `Create`, `Update`, `Delete` e i relativi `Undo` con firma RSA-SHA256, digest, data e destinatario validi. Le Note incorporate devono appartenere allo stesso attore e origin dell’attività ed essere indirizzate all’attore locale, ai suoi follower o al pubblico. Restano in una tabella privata separata dai post locali; `Update` sostituisce la copia e `Delete` conserva soltanto la tombstone. Lo snapshot server legge solo le Note destinate all’utente corrente, converte l’HTML remoto in testo inerte e le marca nel feed come contenuti del Fediverso. Non offre azioni locali che il protocollo non ha ancora collegato. I like remoti sono separati dagli account e dai like locali; i reject registrano la risposta senza confonderla con l’esito HTTP della consegna.

Il recupero della chiave remota e le consegne richiedono HTTPS, applicano la blocklist prima e dopo la connessione, vietano redirect e indirizzi privati o riservati e limitano risposta e tempo di attesa. Le richieste HTTPS usano l’indirizzo già verificato mantenendo hostname e verifica TLS, quindi non eseguono una seconda risoluzione esposta al DNS rebinding. Le chiavi verificate restano in una cache privata per sei ore. Se una firma non corrisponde a una chiave in cache, l’inbox recupera una sola volta il documento dell’attore e riprova, così una rotazione non blocca l’attore fino alla scadenza. Le attività sono deduplicate; dopo il controllo dei duplicati, il database accetta al massimo 120 attività l’ora per la stessa coppia attore remoto–destinatario locale. Rendere privato o sospendere un profilo disattiva la federazione nello stesso aggiornamento e crea un ritiro persistente; la manutenzione accoda la `Delete` dell’attore prima di cancellare i follower remoti.

Gli `Accept`, i `Create` dei nuovi post testuali e i relativi `Delete` entrano in una coda persistente, con una consegna distinta per ogni inbox remota. `POST /api/maintenance` li consegna solo con `FEDERATION_DELIVERY_ENABLED=true`, quattro per esecuzione, con firma HTTP e retry dopo 5 minuti, 30 minuti, 2 ore e 12 ore. Il quinto errore chiude la consegna. La produzione resta disattivata e non è stata provata con server Mastodon o Pixelfed reali.

La libreria candidata è [Fedify](https://fedify.dev/manual/federation), con [licenza MIT](https://github.com/fedify-dev/fedify/blob/main/LICENSE). Gestisce dispatcher, firme e trasporto ActivityPub; l’adapter Postgres evita un servizio Redis separato. Non è stata aggiunta come dipendenza inutilizzata.

Per abilitarla servono:

1. Dominio stabile, rotazione delle chiavi e passaggio controllato dall’anteprima alla produzione.
2. Moderazione, allegati e paginazione degli oggetti remoti già conservati. Storie e DM restano locali.
3. Test incrociati con Mastodon e Pixelfed, moderazione delle istanze e bilancio di banda/storage prima dell’apertura.

Questa parte del brief resta aperta: non presentare SN come interoperabile con il Fediverse finché questi test non passano.

## Funzioni future e limiti attuali

Live streaming avrà un servizio separato e una tabella sessioni collegata agli attori; non deve passare dal piccolo endpoint di upload. E2EE richiederà un protocollo e librerie verificate, gestione chiavi e recupero dispositivi. Donazioni richiederanno una scelta di sostenibilità e la verifica dei termini dell’hosting.

Le cerchie sono implementate localmente con membership privata, inviti accettati, ruoli protetti da RLS, mini-feed, destinazioni multiple, sondaggi, immagine facoltativa, export e cancellazione. Manca il collaudo cloud.

Gli eventi sono implementati localmente: visibilità per cerchia o follower approvati, risposte idempotenti, commenti e aggiornamenti, annullamento, modifica dei dettagli riservata all’organizzatore e album collaborativo disponibile solo dopo l’inizio, con RLS su `events`, `event_responses`, `event_updates` e `event_photos`. Anche qui manca il collaudo cloud.

Le sezioni 6–9 (digest, collaborazioni, espressività e scoperta) sono implementate localmente; resta il collaudo cloud. Il digest e la scoperta intenzionale richiedono query server-side spiegabili, senza profili comportamentali o cronologia delle aperture. Collaborazioni, album condivisi, reazioni, risposte, menzioni e condivisioni interne implementano vincoli idempotenti e devono rispettare blocchi, rimozioni, quote, export e cancellazione account. Ogni dominio va consegnato con migrazione, API, demo offline e test, senza anticipare strutture parziali nello schema di produzione.

La prima schermata carica 40 post, 300 commenti recenti, 100 messaggi recenti e 50 notifiche. Sono disponibili API per paginare post e conversazioni; ricerca interroga anche il database. I contatori commenti/like della schermata attuale derivano dai record caricati: prima di una beta con attività intensa vanno sostituiti da aggregazioni RLS sul DB e va completata la navigazione delle conversazioni più vecchie. L’esportazione scorre tutte le pagine, non solo il feed caricato.

La pagina privacy è una bozza operativa. La scelta della regione UE riguarda residenza dei dati, non nazionalità o indipendenza dei fornitori: Vercel e Supabase non rendono l’infrastruttura interamente europea. Nessuna dichiarazione di conformità GDPR/DSA è stata certificata. Contatti, titolare, basi giuridiche, conservazione effettiva, modalità di ricorso e documentazione dei fornitori vanno completati prima di aprire a utenti reali.

## Profili visitati nativi — 26 novembre 2026

`GET /api/native/person?id=UUID` restituisce soltanto id, username, nome,
biografia e flag privato. `GET /api/native/person/posts` usa l’archivio paginato
esistente, con target validato, nuova verifica del profilo a ogni pagina e RLS
sui post/media; il percorso proprio `profile/posts` resta legato al chiamante.
Entrambe le nuove letture richiedono bearer/MFA e no-store, senza fallback cookie.
Nessun ampliamento del bootstrap o nuova migrazione. Sul client PersonTimeline
isola pagina/cursore dal proprio archivio, scarta risposte superate e pulisce
stato su uscita/background o errore. Foreground e refresh rileggono l’accesso;
nessuna invalidazione push o scrittura follow è introdotta.

## Relazioni native — 26 novembre 2026

`GET/POST /api/native/relationship` e `GET /api/native/requests` usano
native-relationships.ts, identità bearer/MFA e il database RLS del chiamante.
Sei azioni esplicite (follow/unfollow/accept/reject/block/unblock), payload senza
actor e senza toggle. Le richieste sono solo quelle pendenti dirette al chiamante,
con profili visibili e finestra 40+1 per UUID. Il blocco proprio è rileggibile
senza metadati del profilo nascosto. Nessuna migrazione o client amministrativo.

Su iOS le scritture sono single-flight per target e non sono ritentate. Esito
perso: controlli bloccati fino a una lettura riuscita. Revoca e blocco invalidano
snapshot/media privati; diniego locale e generazioni proteggono dalle risposte
concorrenziali precedenti. Il percorso tipizzato nel tab Profilo mantiene aperto
il dettaglio anche se una mutazione rimuove la richiesta da cui è stato aperto.
