# SN — Product

<!-- sn-ios-context:start -->
> **Stato iOS al 24 novembre 2026:** M0/M0.5 concluse, M1 chiusa; M2 foto/video
> funzionanti, audio/pausa/background/VoiceOver confermati. Viewer cloud multi-account aperti.
> Modifica nome/biografia M3.1 implementata, installata e verificata con fixture su iPhone.
> [Stato](docs/STATO-IOS.md) · [Piano M2](docs/PIANO-IOS-M2.md) · [Ripresa](docs/PROSSIMA-SESSIONE.md)
> Restano prova reale e accessibilità del nuovo form; prossimo dominio M3.1 profili/relazioni.
> I verbali datati sotto sono storici; prevale lo stato corrente.
<!-- sn-ios-context:end -->

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

SN è un social generalista in italiano, in stile Instagram, inizialmente per Francesco e i suoi amici. La beta è su invito, limitata a 20 account; l'apertura successiva deve essere graduale, tramite inviti monouso. Le persone lo usano per condividere momenti, pubblicare testo e media e conversare con i propri contatti; non è una community specializzata in fotografia.

## Product Purpose

Creare uno spazio indipendente in cui coltivare relazioni e condividere contenuti senza consumo compulsivo. L'ambizione di lungo periodo è un'alternativa europea, etica e attenta alla privacy alle grandi piattaforme social. Il successo consiste in scambi significativi e controllo da parte delle persone, non nella massimizzazione del tempo trascorso nell'app.

## Positioning

Accesso iniziale su invito, feed cronologico e finito, nessun contatore pubblico di like, nessuna monetizzazione pubblicitaria, privacy predefinita e moderazione umana costituiscono la direzione confermata. E2EE per i messaggi e interoperabilità pianificata con Mastodon/Pixelfed via ActivityPub sono impegni di prodotto: la loro disponibilità va distinta dallo stato di sviluppo. L'indipendenza europea è un obiettivo di prodotto, non una certificazione o una dichiarazione che l'infrastruttura attuale sia interamente europea.

## Operating Context

- Webapp da usare su smartphone e desktop, con interfaccia italiana.
- Percorsi principali: accesso con invito, feed, pubblicazione, storie e video brevi, ricerca di utenti e hashtag, profili e follow, chat tra contatti reciproci, notifiche, impostazioni e moderazione.
- La demo `/demo` funziona localmente, conserva le modifiche in IndexedDB e usa persone e contenuti inventati. Non autentica utenti reali e non invia messaggi ad altre persone.
- Lo stack esistente è Next.js, React e TypeScript, con Supabase per autenticazione, database e storage. Il comando locale è `npm run dev`; l'URL documentato è `http://127.0.0.1:3000/demo`.

## Capabilities and Constraints

- Costo operativo attuale zero: niente upgrade, servizi a pagamento o addebiti automatici. Iscrizioni e upload devono fermarsi ai limiti della beta. La disponibilità dei servizi gratuiti va verificata quando si procede al deploy.
- Beta iniziale: 20 account, profili privati per impostazione predefinita, inviti monouso associati all'email. Quote documentate: 3 MiB per allegato, 40 MiB per persona e 800 MiB complessivi.
- Feed cronologico con caricamento deliberato dei post precedenti e traguardo «Sei in pari». Evitare scorrimento infinito, meccanismi compulsivi e ranking volto a massimizzare il tempo d'uso. I conteggi dei like non sono pubblici nei pulsanti del feed.
- Supporto a testo, foto, video, storie effimere, commenti, follow, blocchi e messaggi tra utenti che si seguono reciprocamente.
- Dal requisito confermato l’11 settembre 2026, i nuovi messaggi ordinari devono restare senza scadenza finché non vengono eliminati. «Chat temporanea», attivabile da un pulsante nella conversazione, applica ai soli nuovi messaggi la durata scelta nelle impostazioni di quella chat: 1 ora, 3 ore, 24 ore, 48 ore, 1 settimana o 30 giorni dall’invio. Il cambio di modalità o durata non modifica lo storico. Questo requisito sostituisce l’autoeliminazione predefinita dopo 24 ore ed è implementato in demo, API e migrazione locale; il collaudo cloud resta da completare.
- Il mittente deve poter modificare un messaggio entro 30 minuti dall’invio originale soltanto se il destinatario non lo ha letto. La modifica non prolunga finestra o scadenza; il server deve verificare atomicamente lettura e modifica, mantenendo E2EE. Mostrare l’etichetta «Modificato».
- Stati richiesti: non inviato (attesa o errore con possibilità di riprovare), inviato (una spunta), consegnato ma non letto (due spunte neutre), letto (due spunte evidenziate). Il riferimento visivo è WhatsApp; ogni stato deve avere un’etichetta accessibile. Download in background e apertura dell’app non equivalgono a lettura.
- Durata e luogo di conservazione restano scelte distinte. La modalità solo dispositivo deve preservare le copie locali non scadute e prevedere consegna delle revisioni e delle ricevute. La revoca dell’accesso e la cancellazione fisica sono operazioni distinte; la pulizia server richiede manutenzione attiva.
- Privacy by design: minimizzazione dei dati, nessun tracker o pixel pubblicitario esterno e nessuna richiesta non necessaria a servizi terzi. Font di sistema o self-hosted, asset locali e architettura portabile.
- Le promesse di sicurezza devono corrispondere a comportamenti verificati. `docs/CRITTOGRAFIA.md` descrive la cifratura dei nuovi messaggi e allegati, chiavi private locali, conservazione sincronizzata o solo dispositivo e storico precedente in chiaro. Il protocollo non ha audit indipendente, non offre forward secrecy dello storico e non nasconde tutti i metadati. Non presentare l'intera piattaforma come zero-knowledge né promettere recupero automatico dello storico su nuovi browser.
- Moderazione manuale, segnalazioni e Note della comunità con fonti e revisione umana motivata. Le note approvate aggiungono contesto senza modificare il post originale. La discussione politica è ammessa; il brief vieta pornografia e contenuti sessualmente espliciti. Le procedure richieste dal brief non vanno dichiarate operative senza verifica.
- Nessuna pubblicità e nessuna monetizzazione via ads. Questo vincolo, confermato il 10 settembre 2026, sostituisce la precedente apertura alle sponsorizzazioni nel brief e nelle decisioni storiche. Eventuali forme di sostenibilità non pubblicitaria restano da decidere; donazioni, federazione, app native e live streaming non sono funzionalità da promettere come disponibili.
- Repository pubblico e componenti open source; la licenza del codice di SN è ancora da scegliere. Pubblicazione del repository non equivale a licenza open source.

## Brand Commitments

Il nome di lavoro è SN. Conservare il linguaggio italiano, il tono sobrio, diretto e accogliente e la centralità delle relazioni. Niente linguaggio da startup SaaS o growth hacking, urgenza artificiale, badge o gamification aggressiva.

Il brief vincola l'identità a un'estetica editoriale europea, calda e accogliente, ispirata alla carta, con contrasti morbidi e testo leggibile. Preferire una palette neutra/calda e gerarchie piatte adatte al feed. Evitare Inter come scelta automatica senza motivazione; valutare carattere nei titoli preservando la leggibilità del corpo. Mantenere uno stile illustrativo proprio e coerente con gli asset in `public/art`.

Anti-riferimenti espliciti: dashboard SaaS generica, gradienti viola-blu, card annidate, riquadri arrotondati con icona sopra ogni titolo; linguaggio visivo dei social pubblicitari, badge di engagement, contatori enfatizzati e notifiche rosse pervasive. Questi sono vincoli forniti dal proprietario, non una nuova definizione di palette, font o componenti.

## Requested Capabilities and Sequencing

Le seguenti richieste guidano la pianificazione futura. Non costituiscono un'attestazione di implementazione né autorizzano a presentarle come già disponibili.

- **Federazione ActivityPub:** l’anteprima locale richiede un opt-in separato e revocabile, poi espone WebFinger, Actor con chiave pubblica, outbox, Note/Create testuali e relativi allegati per i profili pubblici. L’inbox verifica `Follow`, `Like`, `Reject`, `Create`, `Update`, `Delete` e relativi `Undo`; conserva le Note remote in tabelle private e le mostra nel feed con origine esplicita, senza azioni locali non collegate. Recupero chiavi e consegne applicano blocklist, limiti, cache con refresh controllato e pinning DNS. Un worker disattivato per impostazione predefinita firma e ritenta `Accept`, `Create` e `Delete`. Restano moderazione dedicata, collaudo delle consegne e interoperabilità effettiva con Mastodon/Pixelfed. I profili privati non devono essere esposti come attori pubblici federabili.
- **Cerchie:** implementate localmente con inviti tra contatti reciproci, ruoli, mini-feed cronologico, destinazioni multiple, sondaggi, export e cancellazione. Immagine facoltativa implementata e migrazioni applicate; resta il collaudo funzionale cloud.
- **Eventi semplici:** prima versione locale con visibilità per cerchia o follower approvati, risposte idempotenti, commenti, aggiornamenti, annullamento e notifiche essenziali. Modifica dei dettagli e album dopo l’inizio implementati localmente; migrazioni applicate, collaudo funzionale cloud ancora aperto. Nessun ticketing, pagamento, mappa esterna o geolocalizzazione obbligatoria.
- **Digest opt-in:** riepilogo giornaliero o settimanale, disattivato per impostazione predefinita, con massimo cinque elementi e ordinamento spiegabile. Nessun profiling comportamentale o tracciamento delle aperture.
- **Post collaborativi e album:** inviti espliciti, una visibilità comprensibile per album e permessi revocabili. Le transazioni e le RLS devono impedire contributi dopo rimozione, blocco o scadenza dell’accesso.
- **Conversazioni più espressive:** reazioni leggere senza classifica, risposte contestuali, menzioni soggette a consenso e condivisioni interne senza copie pubbliche né contatori di amplificazione.
- **Scoperta intenzionale:** percorsi espliciti e motivati tramite hashtag, contatti e ricerche scelte dalla persona. Nessun feed «Per te», scorrimento infinito, streak o ranking opaco; le metriche di salute devono essere aggregate e minimizzate.
- **Chat di gruppo:** affrontarla dopo la cifratura 1:1 della fase 3. Prevedere membership con ruoli admin/membro, inviti coerenti con il follow reciproco, rimozione dei membri, abbandono e rinomina. Le regole precise su chi può aggiungere chi restano da definire.
- **2FA e sessioni:** TOTP facoltativa per tutti e consigliata ai moderatori. Attivazione, verifica agli accessi successivi e disattivazione protetta da `aal2` sono implementate. La pagina mostra sessione corrente, date di avvio e ultimo accesso, permette la revoca singola o di tutte le altre e non raccoglie IP per questa funzione. MFA e sessione nativa sono confermate dall’utente; gate MFA SQL verificato sul cloud. Il collaudo completo delle sessioni e dei casi limite resta aperto.
- **Sondaggi:** implementati come post con 2–4 opzioni, un voto definitivo per utente e scadenza opzionale. I risultati aggregati sono visibili dopo il voto o la chiusura; l’identità dei votanti non viene esposta al client. Resta il collaudo cloud.
- **Salvataggi:** associazione privata utente–post e sezione «Salvati» nel profilo, accessibile solo al proprietario.
- **Avvisi di contenuto / spoiler:** campo opzionale che nasconde corpo e media dietro un'azione esplicita. Prevederlo prima dell'attivazione della federazione.
- **Ricerca dei contenuti:** estendere utenti e hashtag con ricerca full-text nel testo dei post, rispettandone la visibilità, senza servizi esterni a pagamento; indice Postgres come opzione proposta.
- **Recupero account:** verificare reset password, scadenza breve del link email, invalidazione delle sessioni esistenti dopo il reset e notifica dell'operazione all'utente.
- **Anti-abuso:** rate limiting applicativo implementato per login, registrazione e recupero (rispettivamente 8/15 minuti, 4/ora e 3/ora). Il contatore usa un HMAC dell’email con chiave server: non conserva email o IP ed è inaccessibile ai client. Resta il collaudo cloud. Valutare captcha leggero o proof-of-work locale solo se gli inviti diventano meno chiusi; scelta non ancora confermata.
- **Registro di moderazione:** tracciare chi ha rimosso, bannato o approvato cosa e quando, per trasparenza interna e contestazioni anche con più moderatori.

## Experience Requirements

- Onboarding dopo la registrazione implementato: presenta natura della beta, feed cronologico e finito, moderazione manuale, assenza di pubblicità e accesso diretto alle impostazioni privacy. Viene mostrato una sola volta per account; resta il collaudo cloud del primo accesso.
- Stati vuoti implementati con testi contestuali e piccoli segni illustrativi distinti per feed, salvati, reel, ricerca, messaggi, notifiche e moderazione. Le storie conservano l’invito diretto alla prima pubblicazione.
- Modalità scura implementata con token condivisi, scelta chiara/scura/sistema e preferenza persistente applicata prima del rendering. Il font resta self-hosted e il tema non richiede servizi esterni.
- Il caricamento iniziale usa skeleton coerenti con storie e post, rispetta `prefers-reduced-motion` e mantiene un messaggio accessibile per i lettori di schermo. I caricamenti successivi restano contestuali alle singole viste.
- Micro-interazioni curate: le storie mostrano avanzamento e pausa, il like offre un breve feedback e i contenuti protetti entrano con una transizione discreta. Tutte le animazioni rispettano `prefers-reduced-motion`; i reel conservano il player nativo e l’ingresso morbido dei post senza autoplay o incentivi compulsivi.
- Spiegare prima del primo invio cifrato cosa succede perdendo browser o dispositivo e quali possibilità di recupero esistono realmente.

## Security and Continuity Requirements

- Verificare CSP e security headers, inclusi X-Frame-Options e Referrer-Policy, nella configurazione effettivamente distribuita. La presenza nel codice non sostituisce il controllo del comportamento.
- Predisporre export periodico dei dati e un piano scritto e verificabile di ripristino, oltre all'export JSON personale. Verificare le capacità correnti del piano infrastrutturale senza assumere disponibilità o durata dei backup automatici.
- Per le chiavi E2EE locali, scegliere esplicitamente tra storico irrecuperabile dopo perdita e backup opzionale cifrato dall'utente. Finché non esiste un recupero verificato, comunicarne l'assenza senza promesse implicite.

## Evidence on Hand

- `SN-prompt-progetto.md`: brief di prodotto e requisiti, inclusi obiettivi non ancora interamente implementati.
- `docs/DECISIONI.md`: decisioni della beta e successive fasi di sviluppo.
- `README.md`: avvio locale, funzioni, quote e prerequisiti operativi. Alcune descrizioni storiche della chat sono precedenti alla fase di cifratura: confrontarle con `docs/CRITTOGRAFIA.md` e con l'implementazione prima di riutilizzarle.
- `docs/CRITTOGRAFIA.md`: protocollo attuale, limiti e verifiche della chat.
- La descrizione «senza E2EE» fornita nell'elenco delle nuove richieste riflette uno stato precedente: la documentazione attuale descrive già il lavoro della fase 3. Conservare l'obiettivo E2EE senza retrocedere lo stato documentato; restano necessari i collaudi indicati.
- I moderatori possono sospendere e ripristinare gli account non amministrativi con una motivazione obbligatoria. La sospensione revoca subito l’accesso ai dati applicativi anche con un token ancora valido; entrambe le azioni e le motivazioni entrano nel registro append-only. Un moderatore non può sospendere sé stesso o un altro moderatore da questa interfaccia.
- `app/ap/[...path]/route.ts` e `app/.well-known/webfinger/route.ts` espongono l’anteprima solo in sviluppo con `FEDERATION_DISCOVERY_PREVIEW=true`; altrimenti rispondono 503. L’inbox, la conservazione delle Note remote e la coda firmata sono implementate localmente, ma il worker resta disattivato e manca il collaudo con server federati reali. `proxy.ts` imposta una CSP; `next.config.ts` contiene altri security headers.
- `docs/VERIFICA.md`, `docs/TEST-RESULTS.md` e `docs/ARCHITETTURA.md`: evidenze e limiti tecnici da ricontrollare prima di affermazioni pubbliche.
- Demo e asset locali sono materiale dimostrativo, non testimonianze di clienti o prova di adozione. Non inventare utenti reali, metriche, certificazioni o risultati di audit.
- Il collaudo completo dei servizi cloud e lo stato del deploy richiedono verifica dedicata; questo documento non certifica la disponibilità pubblica della beta.

## Product Principles

1. Favorire relazioni e condivisione intenzionale, rispettando il tempo delle persone.
2. Rendere privacy, visibilità, scadenze e controllo dei dati comprensibili e concreti.
3. Dichiarare solo capacità e garanzie sostenute dall'implementazione e dalle verifiche.
4. Mantenere moderazione umana e trasparenza senza confondere opinioni e affermazioni fattuali.
5. Preservare costo zero nella beta, portabilità e indipendenza dai servizi proprietari non necessari.

## Open Decisions

Non è stato indicato uno standard di accessibilità specifico né ulteriori necessità assistive dei destinatari. Restano aperte la licenza del codice, le decisioni operative per estendere o pubblicare la beta, la sostenibilità non pubblicitaria, le regole dettagliate degli inviti ai gruppi e l'eventuale backup cifrato delle chiavi. Dopo il completamento delle cerchie e il collaudo cloud, l’ordine approvato è: eventi semplici, digest opt-in, post collaborativi e album, conversazioni più espressive, scoperta intenzionale e metriche aggregate.

La direzione di prodotto e le integrazioni sono state confermate dal proprietario il 10 settembre 2026. I vincoli nuovi prevalgono sui documenti storici in caso di conflitto; le descrizioni di implementazione restano soggette alle evidenze tecniche indicate.

## Decisioni aperte sulla chat

Definire chi può cambiare la modalità condivisa della conversazione e la durata, e l’ambito dell’eliminazione manuale (propria copia o entrambi). I requisiti completi e i casi limite sono nella sezione 4 di `SN-prompt-progetto.md`; non descriverli come funzionalità operative prima del collaudo.

- Nella chat «Elimina per me» nasconde il messaggio sui propri browser sincronizzati; «Elimina per tutti» è disponibile solo per i propri messaggi. Entrambi i partecipanti possono modificare modalità e durata condivise.
- Il recupero account non rivela se un indirizzo è registrato. Il link scade dopo 15 minuti; il cambio password revoca tutti i refresh token e richiede un nuovo accesso. Gli access token già emessi durano al massimo 5 minuti. La notifica di cambio password e la consegna del link dipendono dalla configurazione Auth/SMTP del progetto dedicato.
- Le decisioni dei moderatori su note e segnalazioni producono un registro non modificabile dall’app: moderatore, azione, contenuto interessato e data. Il registro è visibile solo ai moderatori e non conserva una copia dei contenuti rimossi.
- La ricerca nel testo dei post usa la configurazione linguistica italiana di Postgres e lo stesso perimetro di visibilità del feed; un indice non rende ricercabili contenuti privati o bloccati.
- I backup manuali devono uscire dal repository già cifrati per una chiave GPG dedicata. Database e oggetti Storage richiedono copie separate; le chiavi private E2EE restano sui dispositivi degli utenti.


## Stato storico iOS e cloud — 15 ottobre 2026 (superato da STATO-IOS.md)

Il proprietario ha richiesto lo sviluppo del client SwiftUI nativo, senza autorizzare
implicitamente una distribuzione pubblica. M0 funzionale è confermata dall'utente;
M0.5 è verificata sul telefono con CryptoKit e ritorno Web Crypto (35 controlli,
più dispositivi e allegato). M1 è ora implementata e installata con feed, profilo e un post con immagine, ma
ha gate manuali aperti. M2 storie è pianificata; chat UI e moderazione native
restano successive. Questo aggiornamento sostituisce il precedente prossimo passo.
Vedi `ios/README.md`, `docs/PIANO-APP-NATIVA.md` e `docs/IOS-CRYPTO-INTEROP.md`.

Supabase `sndb` è collegato con 47 migrazioni; ban di 3 giorni, 1 mese, 6 mesi,
1 anno o permanenti sono disponibili nel pannello web, con motivo e revoca.
Il vincolo MFA è applicato anche nel database. I precedenti riferimenti al cloud
non collaudato restano validi per i flussi non verificati, non significano database
ancora da collegare. La checklist completa della beta e il rilascio restano aperti.
