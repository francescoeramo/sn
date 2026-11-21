# Decisioni del 9 settembre 2026

<!-- sn-ios-context:start -->
> **Stato iOS al 21 novembre 2026:** M1 chiusa per lo sviluppo; M2 foto e video
> implementati e confermati funzionanti dal proprietario. Viewer privati implementati.
> Video: 20 MB / 20 s; importazione MP4 e HEVC/HDR corretta e verificata su iPhone.
> [Stato](STATO-IOS.md) · [Piano M2](PIANO-IOS-M2.md) · [Ripresa](PROSSIMA-SESSIONE.md)
> Restano VoiceOver, background e matrice cloud multi-account; i verbali datati sotto sono storici.
<!-- sn-ios-context:end -->

1. SN è un social generalista, inizialmente per Francesco e alcuni amici. Non è una community specializzata in fotografia.
2. Moderazione manuale. Il modello delle segnalazioni permette in futuro un supporto automatico; nessun servizio AI è necessario oggi.
3. Il costo attuale deve restare zero. Iscrizioni e upload si fermano ai limiti; le donazioni sono una possibilità futura, senza integrazione pagamenti nell’MVP.
4. Componenti open source, niente font o asset richiesti a terzi durante l’uso. Il proprietario ha scelto di mantenere la repository pubblica; la licenza del codice resta da definire.
5. Il feed iniziale è cronologico. Il modello lascia aperti app native, federazione e live streaming, che richiedono verifiche separate.

La beta parte con profili privati per impostazione predefinita, 20 account e file entro 3 MiB. I nomi e i contenuti presenti nella demo sono esempi inventati.

## Prompt aggiornato

L’aggiornamento richiede quattro fasi: feed calmo e storie automatiche; chat effimere e multimediali; E2EE e chiavi locali; Community Notes e sponsorizzazioni approvate manualmente. La federazione è esplicitamente futura. Le sponsorizzazioni sono una predisposizione richiesta, non annunci attivi nella beta.

La prima fase mantiene il feed cronologico con caricamento manuale dei post precedenti e traguardo “Sei in pari”. Il conteggio dei like è consultabile dall’autore, senza numeri nei pulsanti del feed. Le storie immagini avanzano dopo cinque secondi dalla lettura del media, i video al termine o a venti secondi. Pausa, pressione prolungata, cambio scheda e navigazione manuale non consumano il tempo delle immagini in pausa.

## Chat effimera e allegati

I nuovi messaggi scadono dopo 24 ore per impostazione iniziale. Le alternative sono 1 ora, 3 ore, 48 ore, 1 settimana e 30 giorni. Il database calcola la scadenza e respinge durate arbitrarie, anche quando si accede direttamente alle tabelle. Lo storico precedente conserva la sua scadenza originale.

Foto e video usano la preparazione locale già presente; i file audio WebM, Ogg e M4A vengono controllati nel browser (massimo 60 secondi). Il server controlla formato e limite di 3 MiB, ma non certifica la durata dei file ricevuti direttamente via API. Gli allegati chat sono riservati ai partecipanti e non possono essere riutilizzati nei post. Le policy revocano l’accesso alla scadenza; l’endpoint manutenzione elimina record e file. Va programmato prima di aprire la beta.

La demo elimina i contenuti scaduti da IndexedDB all’apertura e durante gli aggiornamenti. Un browser chiuso non può eseguire lavori di pulizia. La chat mostra le scadenze, permette l’invio di soli allegati e conserva la bozza in caso di errore. Questa fase non introduce E2EE né la modalità di conservazione solo sul dispositivo.

## Note della comunità

Ogni membro può proporre una nota di 20–1200 caratteri con 1–3 fonti HTTPS su un post che può leggere. La proposta resta visibile soltanto all’autore della nota e ai moderatori fino all’approvazione. È consentita una sola proposta in attesa per autore e post. Il limite anti-spam è dieci proposte all’ora.

Il moderatore controlla post e fonti, approva o respinge e scrive una motivazione di almeno dieci caratteri. La decisione è atomica, viene notificata all’autore e non cancella né modifica il post. La nota approvata segue la visibilità del post, anche nella ricerca e nei caricamenti successivi. Una nota respinta resta consultabile dal suo autore con la motivazione; può proporne una nuova.

Le fonti sono link aperti deliberatamente dall’utente: SN non le visita, non genera anteprime remote e non dichiara di averne verificato automaticamente il contenuto. Le opinioni e la discussione politica sono ammesse; il testo dell’interfaccia distingue il contesto fattuale dalle opinioni. La coda mostra al massimo 500 note recenti: la paginazione della coda resta necessaria prima di ampliare la beta.

## Aggiornamento del 10 settembre 2026

Il proprietario conferma assenza di pubblicità e di monetizzazione via ads: questo sostituisce la precedente predisposizione per sponsorizzazioni. Il riferimento corrente è `PRODUCT.md`; la roadmap distingue gli obiettivi dal lavoro già realizzato.

Salvataggi privati per post/reel e avvisi di contenuto sono aggiunti alla demo e alle API, con una migrazione separata. Salvare non estende l'accesso al post e non genera notifiche. La raccolta appartiene al singolo utente, anche se moderatore. Gli avvisi nascondono testo, media e commenti fino alla scelta del lettore; quelli delle storie sospendono caricamento e autoplay prima della scelta. La federazione resta disattivata.

## Aggiornamento dell’11 settembre 2026 — requisiti chat

Il proprietario richiede messaggi conservati per impostazione predefinita e autoeliminazione soltanto in «Chat temporanea». Il pulsante è nella conversazione; la durata si sceglie nelle impostazioni della chat. Sono richiesti modifica entro 30 minuti solo prima della lettura e stati dinamici non inviato, inviato, consegnato non letto, letto, con spunte simili a WhatsApp.

Questa decisione sostituisce la scadenza predefinita di 24 ore descritta sopra. Prompt, PRODUCT.md, demo, API e migrazione locale sono aggiornati; applicazione della migrazione e collaudo cloud restano da eseguire. Nessuna modifica retroattiva allo storico cifrato è prevista. Confermati «Elimina per me» e «Elimina per tutti», quest’ultimo solo per i propri messaggi. Entrambi i partecipanti possono cambiare modalità e durata.

## Gestione degli account

I moderatori possono sospendere e ripristinare gli account ordinari con una motivazione di 10–500 caratteri. La sospensione blocca immediatamente l’accesso ai dati tramite i controlli applicativi e le RLS, senza attendere la scadenza del token. Un moderatore non può sospendere sé stesso o un altro moderatore; sospensioni, ripristini e motivazioni entrano nel registro append-only.

## Aggiornamento del 24 settembre 2026 — sezioni 5–9

Il proprietario approva come sviluppo successivo eventi semplici, digest opt-in, post collaborativi e album condivisi, conversazioni più espressive e scoperta intenzionale. Queste sezioni sono requisiti confermati, non funzioni disponibili.

Gli eventi seguono il completamento delle cerchie e il collaudo cloud. Non includono ticketing, pagamenti, mappe esterne o geolocalizzazione obbligatoria. Il digest parte disattivato, contiene al massimo cinque elementi e non registra le aperture. Album e collaborazioni usano inviti accettati, permessi revocabili e una sola visibilità comprensibile. Reazioni, risposte, menzioni e condivisioni interne non introducono classifiche o copie pubbliche. Esplora resta intenzionale e spiegabile; sono esclusi feed «Per te», scorrimento infinito, streak e ranking opaco.

Ogni sezione deve arrivare come blocco completo con schema, API, demo IndexedDB, RLS, privacy, blocchi, quote, export, cancellazione e test desktop/mobile. Il lavoro non autorizza pubblicità, sponsorizzazioni o profilazione individuale.


## 15 ottobre 2026 — stato nativo e moderazione

Il proprietario ha richiesto la continuazione del client SwiftUI con SwiftPM e xtool
su Linux. M0 funzionale è confermata dall'utente; M0.5 è verificata con CryptoKit su
iPhone, rapporto recuperato via USB e verificato dal codice web. Si prosegue con
M1 (feed, profilo e post con immagine). Non è autorizzazione al rilascio pubblico.

Richiesti e implementati ban di 3 giorni, 1 mese, 6 mesi, 1 anno o permanenti, con
motivo obbligatorio, scadenza automatica e revoca anticipata. Il ruolo moderatore è
stato assegnato a francescoeramo su richiesta esplicita. Il controllo MFA database
è stato rafforzato dopo la verifica degli advisor. Nessun upgrade a pagamento.
Le dichiarazioni storiche sulle migrazioni da applicare non descrivono lo stato
attuale di sndb: le 47 migrazioni sono allineate, il collaudo completo resta aperto.
