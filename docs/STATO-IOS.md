# Stato iOS — punto di riferimento per le sessioni

## Ripristino rapido connessione — 3 dicembre 2026

Il servizio di sviluppo `sn-ios-dev` era fermo. Riavviato come unità utente
transitoria su Wi-Fi `192.168.1.251:3000`; `GET /api/native/bootstrap` senza
autenticazione risponde 401, come previsto. Il servizio si arresta al logout o
riavvio del computer: se ricompare «Connessione assente», controllare prima
`systemctl --user status sn-ios-dev` e l’indirizzo Wi-Fi corrente.

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3 è implementata. Restano i collaudi con account reali. [Ripresa](PROSSIMA-SESSIONE.md)
<!-- sn-ios-context:end -->

## M2 e M3 — stato al 3 dicembre 2026

**M2** è implementata. Foto e video reali, audio, pausa, background e VoiceOver
del player sono stati confermati dal proprietario nei checkpoint precedenti.
Per chiudere l’accettazione resta la prova dei viewer su Supabase con autore,
viewer e terzo account, comprese revoca e scadenza reale.
[Matrice M2](IOS-M2-VERIFICA.md).

**M3.4** aggiunge Profilo → Notifiche. L’elenco mostra 40 elementi per pagina,
con data, stato letto e accesso al profilo dell’autore dell’attività quando
visibile. Se il post è accessibile, si può aprire il dettaglio con i controlli
del Feed. Una notifica può essere segnata come letta individualmente.
Preferenze menzioni riusa il valore salvato dal sito, con menzioni abilitate
quando manca una preferenza. Scritture esplicite via bearer/MFA/RLS, rilettura
dopo esito incerto e nessun consenso push richiesto.

In **M3.2** si può rispondere a un commento. Il contesto della risposta viene
letto soltanto se il commento originale è visibile al chiamante. Il server
usa il vincolo esistente per rifiutare risposte a commenti di altri post.

**M3 è implementata.** Profilo → Account bloccati consente lo sblocco con
conferma. Le notifiche aprono i contenuti disponibili, inclusi evento, chat
diretta e scheda del gruppo. Post e commenti si condividono verso una
cerchia o un contatto reciproco. Restano le prove Supabase multi-account,
il picker album reale e VoiceOver sui nuovi flussi. La verifica finale della
correzione dei permessi album è registrata nel verbale M3. La chat cifrata di gruppo
rimane M4.3.
[Contratto e verifiche M3](evidence/ios-m3-chiusura-2026-12-03.md) ·
[Percorso di rilascio](PERCORSO-APP-STORE.md).

## Chat diretta — composizione foto e gestione dei messaggi

- Il selettore foto prepara un JPEG, che l’app cifra prima del caricamento.
  È possibile inviare una foto da sola o con testo.
- La durata dei messaggi temporanei si imposta nella conversazione e si
  applica ai nuovi invii.
- Ogni messaggio si può eliminare per sé. L’autore può anche eliminarlo per
  tutti, con conferma nella schermata.
- Le righe mostrano data e ora locali e, quando prevista, la scadenza.
- Dopo una risposta persa, l’app rilegge la chat e può riprovare lo stesso
  pacchetto con lo stesso ID e lo stesso allegato. Il tentativo richiede i
  medesimi dispositivi confermati, la stessa durata e una finestra utile.
  La busta per il recupero resta in memoria nella conversazione.

Le operazioni riusano il contratto cifrato, Storage e le RPC esistenti.
270 test server, 125 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Su iPhone 37 controlli sintetici hanno verificato anche invio e apertura
della foto e recupero dopo una risposta persa, con un solo caricamento.
[Risultati del collaudo foto e recupero](evidence/ios-direct-chat-photo-retry-2026-12-02.json).
Altri 16 controlli sintetici hanno verificato orario, modifica della
durata ed eliminazione per sé. Tema e avvio normale ripristinati.
[Risultati del collaudo gestione chat](evidence/ios-direct-chat-management-2026-12-02.json).

Restano da provare il selettore foto reale, l’eliminazione per tutti su
iPhone e la conversazione tra due account Supabase. Il prossimo incremento è
la chat di gruppo cifrata. [Verifiche di sicurezza](evidence/security-regression-2026-12-02.md).

## Chat diretta — stati, ricevute e apertura delle immagini

I messaggi in uscita mostrano Inviato, Consegnato o Letto. Alla rilettura
della chat lo stato viene associato alla revisione corrente. L’app invia
la ricevuta di lettura soltanto dopo la decifratura e quando almeno il 60%
dell’area utile del messaggio resta visibile per 300 ms. La RPC esistente
verifica destinatario, revisione e validità del messaggio.

Nelle conversazioni sincronizzate si possono aprire immagini JPEG, PNG
e WebP. L’app scarica la busta media al tocco, autentica e decifra l’immagine
in memoria e la scarta alla chiusura o in background. Nessuna migrazione.

269 test server, 125 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Ventitré controlli sintetici su iPhone
superati per testo, stati, ricevuta visibile e immagine decifrata su richiesta.
Tema e avvio normale ripristinati.
[Rapporto UI](evidence/ios-direct-chat-receipts-images-2026-12-02.json).

## Chat diretta nativa — testo cifrato

Profilo → Messaggi permette di aprire una conversazione tra contatti
reciproci, confrontare i codici dei dispositivi, leggere le buste
sincronizzate e inviare testo cifrato con il protocollo M0.5. Le chiavi
accettate valgono per la schermata corrente. Una variazione dei codici
richiede una nuova conferma. Il passaggio in background cancella i
messaggi aperti dalla vista. Il testo in chiaro rimane in memoria.

Le API bearer riusano RLS, impostazioni di scadenza, convalida del database
e inserimenti del web. Lettura paginata con cursore composto; messaggi
nascosti, legacy e in modalità solo dispositivo esclusi. In caso di esito
incerto l’app rilegge senza reinviare. Nessuna migrazione.

267 test server, 123 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Dieci controlli iPhone sintetici superati,
inclusi testo nascosto prima della conferma, decifratura, un solo invio e
rilettura. Tema e avvio normale ripristinati. Esecuzione
`scripts/check-ios-person.py --chat-thread`.
[Rapporto UI](evidence/ios-direct-chat-2026-12-02.json).
Restano invio di allegati, apertura audio e video, storico legacy,
conservazione solo dispositivo, chat di gruppo cifrata e collaudo Supabase
con due account reali.

## Messaggi nativi — registrazione del dispositivo

Profilo → Messaggi registra l’iPhone per la chat cifrata. La chiave privata
P-256 rimane nel Portachiavi, su questo dispositivo e con separazione per
account. L’API bearer riceve la chiave pubblica, verifica il punto P-256 e
non sostituisce una chiave diversa per un ID già registrato. Ripetere la
registrazione della stessa chiave è idempotente. Il protocollo delle buste
cifrate rimane quello verificato in M0.5. Nessuna migrazione.

265 test server, 123 XCTest Linux, 3 test del modulo crittografico, lint,
typecheck e build web/Darwin riusciti. Installazione USB Verifying 100%.
Cinque controlli iPhone superati, inclusa riapertura di una chiave sintetica
nel Portachiavi e registrazione della sola parte pubblica. Tema e avvio
normale ripristinati. Esecuzione `scripts/check-ios-person.py --chat-device`.
[Rapporto UI](evidence/ios-chat-device-2026-12-02.json).

L’incremento di chat diretta è descritto nella sezione precedente.

## Gruppi chat nativi — elenco e inviti

Profilo → Gruppi chat mostra i gruppi di cui si è membri e gli inviti ricevuti.
Si può creare un gruppo e accettare o rifiutare gli inviti. Elenchi paginati,
identità bearer, RLS e RPC esistenti. La conversazione e i messaggi cifrati
restano un incremento successivo.

264 test server, 122 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Dodici controlli iPhone superati per lista, invito e creazione, con ripristino
del tema e dell’avvio normale. [Rapporto UI](evidence/ios-chat-groups-2026-12-02.json).

## Cerchie native — primo incremento

Da Profilo → Cerchie si possono vedere le cerchie e gli inviti ricevuti,
rispondere agli inviti e leggere i post delle cerchie di cui si è membri.
La lettura a pagine controlla l’appartenenza a ogni richiesta e usa RLS.
La risposta riusa la RPC esistente. Nessuna migrazione.

263 test server e 121 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Sette controlli iPhone superati per invito,
accettazione e apertura del post riservato. Tema e avvio normale ripristinati.
[Rapporto UI](evidence/ios-circles-2026-12-02.json).

## Feed a icone, carosello e foto profilo — 2 dicembre 2026

Le azioni del post e la barra inferiore mostrano icone con etichette
accessibili. I post con più allegati hanno un carosello a pagine, nominato
Carosello per la lingua italiana e Carousel per l’inglese. L’album condiviso
resta la raccolta collaborativa. Le didascalie seguono la pagina selezionata.

La foto profilo si può impostare o rimuovere da Profilo → Foto profilo.
Compare accanto all’autore, nei profili e nella barra personale. Il client
riduce la foto a una miniatura JPEG da 192 pixel e la conserva solo in RAM
durante la sessione. Il server include la foto in esportazione e la rimuove
in cascata con il profilo. La migrazione `20261202185404_profile_avatars.sql`
è stata applicata con autorizzazione a `sndb`. Il catalogo remoto conferma RLS,
quattro policy e lettura anonima negata.

262 test server, 120 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Sei controlli iPhone in chiaro e scuro superati per icone, foto nella barra,
accesso al profilo e cambio di pagina del carosello. Tema e avvio normale
ripristinati. Esecuzione `scripts/check-ios-person.py --feed-ui`.
[Rapporto UI](evidence/ios-feed-icons-avatar-carousel-2026-12-02.json).
Altri 28 controlli su iPhone hanno verificato commenti e reazioni dalla
barra a icone. [Rapporto delle regressioni](evidence/ios-feed-icon-actions-2026-12-02.json).
Il picker reale e il flusso foto con più account restano da verificare.

## M3.3 — inviti e permesso di contribuire

Profilo → Inviti agli album permette di accettare o rifiutare gli inviti
ricevuti. Nella scheda Collaboratori l’autore può invitare contatti reciproci,
rimuovere persone e modificare il permesso di aggiungere foto. Il permesso
media viene aggiornato da solo. Il rifiuto modifica esclusivamente un invito
pendente, anche se un altro dispositivo ha appena accettato. Le anteprime
rispettano gli avvisi contenuto.

Migrazione additiva `20261202183346_native_collaboration_commands.sql`
applicata con autorizzazione a `sndb`. Il catalogo remoto conferma entrambe
le RPC con esecuzione per authenticated e accesso negato ad anon.
Il rollback richiede prima il ripristino del server che non chiama le due
RPC, poi una nuova migrazione che le rimuova. I dati esistenti sono preservati.

260 test server e 119 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Ventitré controlli iPhone in chiaro e scuro
superati per accettazione, rifiuto e revoca del permesso foto. L’app e il tema
sono tornati alla configurazione iniziale. Esecuzione `scripts/check-ios-person.py
--collaboration`. [Rapporto UI](evidence/ios-album-collaboration-2026-12-02.json).

Resta la verifica con più account reali su Supabase. L’album è stato
collaudato con la foto di collaudo interna in luogo del picker di sistema.

## M3.3 — contributi fotografici e prima personalizzazione iOS

Autore e collaboratori con il permesso media possono aggiungere foto a un
album aperto, con didascalia facoltativa. L’autore e chi ha aggiunto una foto
possono rimuoverla. Il server riusa le RPC, le quote e l’upload esistenti.
Dopo un esito ambiguo l’app rilegge l’album e sospende l’invio corrente.

Il Feed ha fondo carta adattivo, accento terracotta e titolo SN in serif
di sistema. I controlli usano le convenzioni SwiftUI e Dynamic Type.

258 test server, 118 XCTest Linux e build web/Darwin riusciti. Installazione
USB Verifying 100%. Dieci controlli iPhone in chiaro superati con foto
sintetica, upload, aggiunta, rimozione e ripristino dell’avvio normale.
Esecuzione `scripts/check-ios-person.py --album --contribute-album`.
[Rapporto UI](evidence/ios-album-contributions-2026-12-02.json).

## M3.3 — chiusura dell’album da parte dell’autore

L’autore può chiudere l’album dopo conferma esplicita. Le foto già presenti
restano leggibili. La RPC esistente verifica il proprietario e impedisce
nuovi contributi. Il client effettua un solo invio e rilegge lo stato dopo
qualsiasi esito, senza ritentare la scrittura.

257 test server, inclusa la chiusura negata al collaboratore in PGlite,
117 XCTest Linux, lint, typecheck e build web/Darwin riusciti. Installazione
USB Verifying 100%. Sette controlli sintetici su iPhone superati, inclusi
conferma, invio singolo, rilettura e foto conservata. Tema e avvio normale
ripristinati. Esecuzione `scripts/check-ios-person.py --album --close-album`.
[Rapporto UI](evidence/ios-album-close-2026-12-02.json).

## M3.3 — lettura degli album collaborativi

I post collaborativi visibili aprono un album nativo con stato di chiusura,
foto e didascalie. L’API bearer usa RLS del chiamante e pagine finite da
40 foto ordinate per data e UUID. Il client scarica le foto attraverso
l’endpoint media privato e rilegge l’album al ritorno in primo piano.
I controlli restano sotto l’avviso contenuto quando presente.

256 test server e 116 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Sette controlli UI sintetici superati,
inclusi album chiuso, seconda pagina e due letture media. Ripristinati tema
e avvio normale. Esecuzione `scripts/check-ios-person.py --album` nel venv
pymobiledevice3. [Rapporto UI](evidence/ios-album-read-2026-12-02.json).

Le sezioni sopra documentano gli incrementi successivi.

## M3.2 — ricerca testuale dei post

Dal Feed, Cerca apre la ricerca italiana già usata dal web. L’API bearer
restituisce solo post ordinari visibili, in pagine 40+1 ordinate per data e
UUID. La query parte al comando Cerca. Cambiare testo elimina i risultati
precedenti. Le schede riusano avvisi, media privati, commenti, reazioni e
salvataggi. Nessuna migrazione.

255 test server, 115 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Otto controlli sintetici iPhone superati,
inclusi digitazione, invio esplicito, primo risultato e seconda pagina.
Tema e avvio normale ripristinati. Esecuzione `scripts/check-ios-person.py
--search` nel venv pymobiledevice3. [Rapporto UI](evidence/ios-search-2026-12-02.json).

Restano i collaudi Supabase multi-account.

## M3.3 — voto e risultati dei sondaggi

La scheda nativa apre il sondaggio su richiesta. Il server restituisce la
scelta personale e i risultati aggregati dopo il voto o la chiusura. Il
voto usa la RPC esistente con l’identità bearer; Postgres verifica
visibilità, scadenza, opzione e unicità del voto. Dopo ogni invio il
client rilegge lo stato. In caso di esito incerto non ripete la scrittura.

254 test server e 114 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Sei controlli sintetici iPhone superati:
scelte senza totali, voto singolo, rilettura e risultati. Tema e avvio normale
ripristinati. Esecuzione `scripts/check-ios-person.py --poll` nel venv
pymobiledevice3. [Rapporto UI](evidence/ios-poll-vote-2026-12-02.json).
Resta il ciclo degli album collaborativi M3.3.

## M3.2 — reazioni private ai post

La scheda di un post ordinario offre le otto reazioni già presenti sul web.
Il client legge soltanto la reazione del chiamante. Scelta, sostituzione e
rimozione usano un comando esplicito, con bearer, MFA e RLS. L’esito ambiguo
richiede rilettura. L’avviso contenuto nasconde il controllo fino alla rivelazione.

250 test server, 113 XCTest Linux e build web/Darwin riusciti. Installazione
USB Verifying 100%. Nove controlli UI sintetici superati per selezione e
rimozione, con tema e avvio normale ripristinati.
[Rapporto UI](evidence/ios-reactions-2026-12-02.json).

Il collaudo Supabase multi-account resta aperto.

## M3.2 — salvati nativi

Dalla scheda del post si può salvare nella raccolta privata. Profilo → Salvati
mostra la raccolta paginata e consente la rimozione. Il nuovo endpoint
`GET/POST /api/native/saved` usa bearer e RLS e riusa l’operazione web esplicita.
La lettura nativa usa un elemento di lookahead per determinare la fine.
Al ritorno in primo piano e dopo la rimozione la raccolta viene riletta.
Nessuna migrazione o scrittura Supabase con dati sintetici.

249 test server, 112 XCTest Linux, lint, typecheck e build web/Darwin riusciti.
Installazione USB Verifying 100%. Nove controlli UI sintetici riusciti con
salvataggio, lettura, rimozione, raccolta vuota e ripristino dell’avvio normale.
Automazione `scripts/check-ios-person.py --saved` nel venv pymobiledevice3.
[Rapporto UI](evidence/ios-saved-2026-12-02.json).

## M3.2 — lettura e invio dei commenti

Disponibile `GET /api/native/post/comments?id=UUID`. Bearer obbligatorio,
identità verificata e query con RLS del chiamante. Il post deve essere visibile
e di tipo ordinario. La pagina contiene fino a 40 commenti, dal più recente,
con cursore composto `before` e `comment_id` per timestamp uguali.
Le risposte personali sono no-store. Nessuna migrazione richiesta.

Su iOS i commenti si aprono dalle schede dei post e si caricano a richiesta.
La chiusura o il passaggio in background elimina le pagine dalla vista.
Il client conserva l’avviso contenuto e rilegge dopo le modifiche locali
alle relazioni. Verifica: 248 test server e build web, 111 XCTest Linux e
build Darwin. Il backend Wi-Fi risponde a `192.168.1.251:3000`.
Dopo il login Apple, il primo provisioning ha restituito 409. Il secondo
tentativo ha installato via USB con Verifying 100%. Quattordici controlli
sintetici sono passati su iPhone, inclusi apertura, seconda pagina, chiusura,
digitazione, un solo invio alla fixture, svuotamento della bozza e
rilettura. Tema e avvio normale ripristinati. Esecuzione ripetibile con
`scripts/check-ios-person.py --comments --write-comment` nel venv
pymobiledevice3. [Rapporto UI](evidence/ios-comments-2026-12-02.json).
Resta la prova multi-account Supabase.

Il POST sullo stesso endpoint accetta solo ID del post e testo (1–1000
unità UTF-16 dopo trim). Riusa la scrittura web e l’identità del chiamante.
Il client avvia un solo invio per post. Dopo un esito ambiguo mantiene la
bozza nella scheda aperta e richiede una nuova lettura della prima pagina
prima di consentire un altro invio. Dopo una conferma ricarica l’elenco.

Quota residua del servizio non osservabile.

## Pubblicazione avanzata — 26 novembre 2026

Implementati carousel fino a 10 foto con ordine, descrizioni VoiceOver e
didascalie; sondaggi con 2–4 risposte e durata; apertura collaborazioni con
massimo 10 inviti ai contatti reciproci. API native/post e RPC esistenti,
bearer/MFA/RLS preservati, nessuna migrazione o modifica cloud.
Il bootstrap include metadati dei nuovi contenuti e le due direzioni dei follow
propri. Un blocco pendente rimuove anche i contatti invitabili, senza ripristino
da refresh concorrenti: regressione riprodotta e poi corretta.

108 XCTest Linux e 245 test server/regole passati; lint, typecheck e build
web/Darwin passati; installazione finale Verifying 100%. UI carousel 106 e
collaborazione 72 controlli passati. Suite poll/lost parziali; revisione recapture
per le catture a testo massimo, stop alle ripetizioni richiesto dal proprietario.
Esiti e limiti nel
[verbale dedicato](evidence/ios-advanced-publishing-2026-11-26.md).
Lo sviluppo non chiude voto/risultati o ciclo degli album nativi; multi-account
cloud e nuovo ascolto VoiceOver restano aperti.

Il checkpoint relazioni a0f1001 è già su origin/main. Prossimo incremento:
M3.2 dettaglio post/commenti/reazioni/salvati, con contratto di una singola fetta.
Gestione globale bloccati ancora aperta senza bypass RLS. Questo aggiornamento
prevale sui prossimi passi dei verbali precedenti, anche se hanno la stessa data.
Quota residua del servizio non osservabile.

## Relazioni native — 26 novembre 2026

Implementati comandi espliciti Segui, Annulla richiesta/Smetti di seguire,
Accetta/Rifiuta e Blocca/Sblocca nel dettaglio del profilo. Richieste ricevute
accessibili dal proprio Profilo, elenco finito a pagine 40+1 ordinate per UUID
(la tabella esistente non ha timestamp). Lo sblocco nel dettaglio non ripristina
le relazioni cancellate; la gestione globale dei profili bloccati resta successiva.

API GET/POST native/relationship e GET native/requests: bearer/MFA/RLS,
allowlist stretta e ID del chiamante derivato dalla sessione. Nessun toggle,
nessun ampliamento di /api/action, nuova migrazione o operazione cloud.
Scrittura una sola volta, lock per profilo, rilettura dopo esito perso.
Rifiuto/annullamento agiscono solo sulla direzione e sullo stato appropriati.

Contenuti locali e cache RAM eliminati alla revoca; refresh concorrenti e pagine
precedenti al blocco non possono ripristinare i dati. Nuove regressioni riprodotte
prima del fix e poi passate. 103 XCTest Linux e 237 test server/regole, lint,
typecheck e build web/Darwin passati. 62 controlli UI sintetici iPhone passati,
più 45 di regressione profili, con impostazioni e avvio normale ripristinati.
Revisione nativa separata ship, nessuna correzione materiale. Verifica finale installer non
attestata (trasferimento concluso, callback assente); nuovo codice osservato al runtime.
UI/runtime e limiti nel
[verbale relazioni](evidence/ios-relationships-2026-11-26.md).
VoiceOver del precedente incremento confermato; nessun nuovo ascolto manuale
sui controlli di relazione o test multi-account cloud attestato. Quota residua
non osservabile. Nessun deploy pubblico o invio reale di follow dall’agente.
Prossimo singolo incremento: contratto della gestione globale dei blocchi senza
bypass RLS, poi M3.2 dettaglio post/commenti. Non dichiarare chiusa la parità iOS.

## Conferma VoiceOver del proprietario — 26 novembre 2026

Il proprietario conferma «il voiceover funziona» dopo la consegna M3.1.
VoiceOver confermato per proseguire lo sviluppo; non è un nuovo audit automatico
o una verifica esaustiva di ogni stato. Le prove multi-account sul backend reale
restano aperte, distinte dai test locali già passati.

## Profili degli autori e ripristino rete — 26 novembre 2026

Risolto «Connessione assente»: servizio locale inattivo e indirizzo della build
precedente non più assegnato. Backend Wi-Fi autorizzato riavviato su
`192.168.1.11:3000`, endpoint/ATS riallineati; build Darwin e installazione USB
Verifying 100%. Il proprietario conferma che ora il form carica e funziona.
Questa conferma non attesta una nuova prova VoiceOver o il salvataggio completo.

Seconda fetta M3.1: dal nome dell’autore nel feed si apre il suo profilo con
nome, username, biografia, indicazione privato e archivio dei post visibili.
Pagine 40+1, ordine data/UUID, esclusione storie/scaduti/cerchie come archivio
esistente; API `GET /api/native/person?id=UUID` e `native/person/posts` con
bearer obbligatorio, MFA/RLS e no-store. Il vecchio archivio proprio conserva
il vincolo al chiamante. Nessuna scrittura follow o modifica cloud/schema.

Stato visitato separato dal profilo proprio, duplicati scartati, cancellazione
alle uscite/background e rilettura al foreground; errore/accesso perso rimuove
le pagine precedenti. Risposte ed errori tardivi dopo logout sono ignorati.
Non è una revoca push: mentre la schermata resta aperta vale la successiva
lettura/refresh. Le immagini riusano il percorso privato RAM esistente.

95 XCTest Linux e 224 test server/regole passati, inclusi test RLS PGlite per
privato, richiesta pendente, approvazione, revoca e blocco. Lint/typecheck e build
web/Darwin riusciti; 45 controlli UI iPhone passati con tema/testo/avvio normale
ripristinati. Il primo tentativo web si era fermato sull’avviso sicurezza
dipendenze, senza aggiornamenti automatici. Prove iPhone e limiti nel
[verbale M3.1](evidence/ios-person-profile-2026-11-26.md).

Prossimo singolo incremento: M3.1 relazioni/follow con richieste e annullamento,
prima definendo operazioni esplicite senza retry delle scritture ambigue.
VoiceOver confermato dal proprietario sopra; viewer M2 multi-account cloud ancora aperti.
Quota residua del servizio non osservabile. Nessun deploy pubblico o push implicito.

## Ripresa e modifica del profilo — 24 novembre 2026

Il proprietario conferma audio, pausa/ripresa, ritorno dal background e VoiceOver
nel player delle storie: gate manuali del player M2 chiusi per proseguire.
La matrice cloud viewer multi-account resta non attestata e distinta.

Primo incremento M3.1: modifica del proprio nome e biografia implementata.
`GET/POST /api/native/profile` richiedono bearer/MFA e RLS del chiamante;
POST accetta soltanto `display_name` (1–60) e `bio` (0–300), normalizzati,
con limiti UTF-16 condivisi con il sito. Nessun cambio di username, privacy,
relazioni o schema. Editor nativo con caricamento, errori, conferma scarto,
blocco invii concorrenti e rilettura esplicita dopo esito ambiguo.
Logout scarta risposte tardive; un bootstrap precedente non ripristina il vecchio
profilo. Nessun retry automatico della scrittura.

Backend Wi-Fi autorizzato ripristinato su `192.168.1.251:3000`, servizio utente
`sn-ios-dev`; endpoint/ATS aggiornati nella build. Indirizzo locale da riverificare.
Build Darwin e installazione finale riuscite, Verifying 100%, con xtool 1.24.0
separato dopo l’accesso Apple effettuato dal proprietario. Prova sintetica USB:
nome aggiornato, rilettura, limite 60, conferma scarto e chiaro/scuro verificati;
app normale e tema iniziale ripristinati. 89 XCTest Linux e 220 test server passati,
lint/typecheck riusciti. Build web fermata dall’avviso sicurezza delle dipendenze.
Resta la prova manuale sul proprio account e VoiceOver/Dynamic Type del nuovo form.
Prossimo incremento dopo conferma: proseguire M3.1 con profili altrui/relazioni.
Verifiche e prossimo passo: [incremento profilo](evidence/ios-profile-edit-2026-11-24.md).
Quota residua del servizio non osservabile. Nessun deploy o cambiamento cloud.

## Conferma del proprietario e checkpoint — 21 novembre 2026

Dopo la correzione dell'importazione video il proprietario conferma «ok funziona».
La conferma chiude il problema segnalato di preparazione/caricamento del video
reale. Foto già pubblicata e vista con conferma precedente. M2.3 funzionale per
proseguire; M2.4 viewer privati implementata, senza nuova attestazione multi-account.
Non attribuire a questa frase prove specifiche di audio, pausa/background,
VoiceOver, scadenza reale o tutti i ruoli cloud.

Build finale installata via USB, Verifying 100%, avvio normale ripristinato.
52 controlli interni iPhone superati (incluse importazione MP4 e MOV HEVC/HDR);
80 UI video, 28 fuori schermo, 28 foto per tema e 56 composer nei run datati.
82 XCTest Linux e 213 test server nella verifica M2 iniziale; 106 test mirati
per il limite video, typecheck/lint e build Darwin riusciti successivamente.
I risultati delle esecuzioni finali sono in TEST-RESULTS.md e nel report di accettazione.

Limiti correnti: video 20.000.000 byte / 20 secondi, sorgente iOS 64 MiB;
foto 3 MiB. Quote aggregate 40 MiB per utente e 800 MiB totali invariate.
Migrazione `20261121183220_video_file_limit.sql` autorizzata, applicata a `sndb`
e verificata; nessuna nuova operazione cloud richiesta per la ripresa.

Prossimo passo: chiudere i controlli manuali rimasti della matrice M2 con il
proprietario, poi scegliere il prossimo incremento del piano nativo. Non
reimplementare M2.2/M2.3 né ripetere crypto M0.5. Evidenza di accettazione:
`docs/evidence/ios-m2-owner-acceptance-2026-11-21.md`. La quota residua del
servizio non è osservabile. I checkpoint sottostanti descrivono gli stati precedenti.


## Correzione importazione video — 21 novembre 2026

Riprodotto l'errore di preparazione: il picker copiava ogni video in un file
con estensione `.source`, non riconosciuta da AVURLAsset. I precedenti test
usavano direttamente `.mp4` e non coprivano quel passaggio. Entrambe le nuove
prove con `.source` sono fallite su iPhone (MP4 e MOV HEVC/HDR sintetici).

Il percorso condiviso `StoryMovie.importFile` conserva ora soltanto estensioni
video ammesse (mov/mp4/m4v, fallback mov), sempre con nome casuale. Protezione,
pulizia, limite sorgente 64 MiB, durata 20 s e risultato 20 MB invariati.
Aggiunto messaggio con fase e codice numerico per errori prima generici, senza
nomi/percorso/metadati personali. Nessuna modifica cloud aggiuntiva.

Build Darwin riuscita; 52 controlli interni iPhone superati, incluse importazione
e conversione di MP4 e MOV HEVC Main10 HLG sintetici attraverso il nuovo metodo.
Installazione finale verificata al 100% e avvio normale ripristinato.
Il picker reale della libreria e la pubblicazione
restano da confermare dal proprietario. Evidenza: `ios-video-import-fix-2026-11-21.json`
in `docs/evidence/`. Quota residua del servizio non osservabile.


## Limite video portato a 20 MB — 21 novembre 2026

Su richiesta del proprietario, video MP4/WebM fino a 20.000.000 byte nell'upload
server e nel database; exporter iOS MP4 allineato a 20 MB. Foto e altri allegati
restano a 3 MiB, sorgente iOS entro 64 MiB e durata massima 20 s. Quote aggregate
invariate (40 MiB per utente, 800 MiB totali). Non è un aumento della durata.
Migrazione autorizzata e applicata a `sndb`, versione `20261121183220`, con
vincolo per MIME e bucket `media` verificati dopo l'applicazione.
Build Darwin e installazione USB Verifying 100% riuscite; 106 test mirati,
typecheck/lint e 50 controlli interni iPhone superati. App normale ripristinata.
Il proprietario deve riprovare il video reale: il successo dell'upload personale
non è ancora attestato. Evidenza: `docs/evidence/ios-video-20mb-2026-11-21.json`.
Le sezioni precedenti sotto conservano la cronologia e i relativi limiti.


## M2.3 e M2.4 — 21 novembre 2026

Video e visualizzazioni private implementati, build Darwin riuscita.
Contratto e matrice puntuale in [IOS-M2-VERIFICA.md](IOS-M2-VERIFICA.md).
82 XCTest Linux, 213 test server/regole e build web riusciti; i 64 test PGlite
includono isolamento viewer, blocco, scadenza e cancellazione. Nessuna nuova
migrazione o modifica Supabase eseguita dall'agente.

Video: sorgente fino a 64 MiB, massimo 20 secondi, conversione fuori UI in MP4
H.264 (preset 640×480), massimo 20 MB; rimozione dei metadati originali.
File temporanei con protezione completa, cancellazione, audio muto iniziale,
pausa/fine video, pulizia a chiusura/Nascondi/background e ripresa dalla posizione.
Il server verifica MIME/byte/proprietà, non decodifica la durata del filmato.

Ricevuta solo con media nell'area visibile, consenso e primo piano; il video
richiede il primo fotogramma pronto. Nessun retry automatico degli esiti ambigui.
Viewer privati dell'autore, pagine 40+1 e cursore viewed_at/viewer_id. Controllo
RLS/scadenza all'apertura, foreground e ogni 15 s; rifiuti rimuovono anche cache
RAM e risposte media tardive. Non è una revoca push immediata.

Prove UI già raccolte su iPhone: 80 controlli video/viewer e 28 controlli di
media fuori schermo. Nessun download/ricevuta prima del consenso, ricevuta unica,
nessuna ricevuta fuori schermo e pulizia del file verificati con fixture .invalid.
Diagnostica conclusiva: 50 controlli riusciti dopo la correzione dell'export.
Il test iniziale troppo ampio cercava un contenitore senza alcun metadato;
la prova finale verifica che titolo/posizione/codificatore originali sintetici
non siano inoltrati. Campi generati dal codificatore non vengono dichiarati assenti.
Clip audio verificata e build installata con Verifying 100%. Regressioni foto
concluse: 28 controlli in scuro, 28 in chiaro e 56 del composer, anche con testo
massimo. Controlli OCR a testo limitati alla fixture video; foto e app normale
conservano le icone. App normale e preferenze ripristinate. Richiesto al
proprietario il collaudo manuale; telefono lasciato libero per la prova.

**Gate manuale ancora aperto:** audio/pausa e ritorno dal background specifici,
VoiceOver del player aggiornato. Il flusso video corretto è confermato sopra. Per viewer
multi-account cloud servono due account di prova autorizzati; i test embedded
non equivalgono a tale verifica. M2 non dichiarata integralmente collaudata.
Quota residua del servizio non osservabile.


## M2.2 — 21 novembre 2026

Pubblicazione storie foto implementata e installata via USB, Verifying 100%.
Accesso Apple ripristinato dal proprietario con xtool 1.24.0; primo provisioning
409 superato al secondo tentativo. 32 controlli interni iPhone e 56 controlli
finali del composer chiaro/scuro superati; testo massimo applicato e ripristinato.
Corretto il composer che si chiudeva al cambio Dynamic Type: presentazione nel
contenitore stabile del Feed. Tema e avvio normale ripristinati.

**Conferma del proprietario:** dopo aver ripristinato Supabase, sospeso per
inattività, ha pubblicato la storia ed è riuscito a vederla. M2.2 è funzionante
sul percorso principale e chiusa per il prossimo incremento di sviluppo.
Il 503 auth_unavailable era stato riprodotto anche con un refresh sintetico;
sospensione e ripristino cloud sono riferiti dal proprietario, non operazioni
dell'agente. La conferma non attesta un nuovo ascolto VoiceOver o tutti i casi
reali di errore/visibilità. Prossimo incremento: **M2.3 — video**.

- Composer condiviso con M1: foto obbligatoria, descrizione 128 unità UTF-16,
  avviso 160, testo alternativo 300, conferma scarto, preparazione JPEG e
  revisioni di selezione esistenti. Upload conservato dopo rifiuto di validazione.
- `POST /api/native/story`: bearer obbligatorio senza fallback cookie,
  identità/MFA/RLS esistenti; JPEG di proprietà verificato su media_assets.
  Una sola foto, nessun carousel, sondaggio o canale. Validazione e mutazione
  condivise; scadenza 24 ore e quote restano nel dominio/database esistente.
- Ricevuta JSON verificata; risposta persa/non valida blocca il nuovo invio
  nel composer e chiede di controllare le storie. Nessun retry della scrittura.
  Le letture iniziate prima della pubblicazione non sovrascrivono il refresh.
- 75 XCTest Linux e 206 test server/regole riusciti; lint e typecheck riusciti.
  Build Next.js riuscita alla ripetizione dopo interruzione per avviso sicurezza
  della versione installata. Nessun aggiornamento dipendenze eseguito.
- Build Darwin su Swift 6.4.2, SDK iPhoneOS 27.0. SDK locale nuovamente registrato;
  header Clang riallineati al compilatore Swift LLVM 21 dopo che xtool aveva
  copiato quelli del Clang di sistema 23. Cache di build precedente spostata
  in /tmp. Flag cross-import-overlays esplicito nel target SwiftPM per PhotosUI.
- Wi-Fi autorizzato dal proprietario: backend locale attivo e base URL/ATS
  aggiornati a `192.168.1.14:3000`. Endpoint native/stories senza bearer: 401.
  La build finale installata usa il nuovo indirizzo.

Runner eseguiti: diagnostica interna e `scripts/check-ios-m2-composer.py`.
Fixture HTTP .invalid, foto sintetica; scarto senza invio, un solo upload/invio,
refresh dopo pubblicazione, chiaro/scuro e massimo Dynamic Type con ripristino.
Le prime prove OCR sono fallite; il runner finale riconosce i controlli di
sistema con ritagli/canali verificati dopo il marcatore della fixture.
Nessuna galleria personale o scrittura cloud nelle prove automatiche.
Pubblicazione e visione reali confermate dal proprietario sull’account già aperto.
Nessuna modifica schema/cloud, pubblicazione automatica, deploy o nuovo test crypto
eseguiti dall’agente. Video e ricevute restano da implementare.
Quota residua del servizio non osservabile.
Evidenza: [rapporto M2.2](evidence/ios-m2-composer-2026-11-21.json).


Nota strumenti del **14 novembre 2026**: nessun nuovo incremento o test iOS
eseguito. Stato applicativo sotto invariato, prossimo incremento **M2.2**.
OpenCode e memoria aggiornati: [OPENCODE.md](OPENCODE.md),
[ripresa](PROSSIMA-SESSIONE.md) e [percorso App Store](PERCORSO-APP-STORE.md).
Le istruzioni storiche che invitano a iniziare M1/M2.1 non prevalgono su questo stato.

Aggiornamento: **27 ottobre 2026, fine sessione**.

## Accettazione del proprietario — 27 ottobre 2026, fine sessione

Il proprietario ha chiesto: «consideralo funzionante, aggiorna i file .md, i push e fermati».
M2.1 è quindi accettata come funzionante per proseguire lo sviluppo. Questa è
un’accettazione esplicita del proprietario: non attesta un nuovo ascolto VoiceOver,
un nuovo audit o una nuova esecuzione dei test. Il rapporto tecnico conserva i
limiti originali. Sessione fermata dopo aggiornamento documentale e push.
Prossimo incremento alla ripresa: **M2.2 — pubblicazione storie foto**.

 M1 chiusa per la tappa di sviluppo: picker e VoiceOver confermati,
contrasto corretto e Dynamic Type massimo verificato su iPhone. Non è un audit
di accessibilità certificato o un rilascio pubblico.

## Stato acquisito

| Tappa | Stato | Evidenza e limite |
| --- | --- | --- |
| M0 — sessione | Funzionante su iPhone | Login, MFA, rinnovo, logout/riapertura e recupero offline confermati; le singole conferme non certificano tutta la matrice tecnica |
| M0.5 — crypto 1:1 | Completata | Rapporto CryptoKit/Web Crypto del 15 ottobre: 35 controlli, tre dispositivi e allegato; nessuna chat UI o trasferimento storico impliciti |
| M1 — feed, profilo e foto | Chiusa per la tappa di sviluppo | Feed e archivio proprio paginati, pubblicazione con una foto, avvisi e recupero sessione; evidenze di accettazione sotto |
| M2 — storie native | M2.1 accettata come funzionante dal proprietario; prossimo incremento M2.2 | [Piano M2](PIANO-IOS-M2.md), lettura indipendente e player foto; pubblicazione, video e ricevute native da sviluppare |
| Parità completa e rilascio | Da completare | Interazioni, altri profili/modifica profilo, chat, gruppi, cerchie, eventi, registrazione/recovery e distribuzione hanno lavoro separato |

## Ultime evidenze, senza riesecuzione in questa sessione

Il consolidamento del 27 ottobre in [README iOS](../ios/README.md) riporta:

- `npm run check`: lint, typecheck, **193 test** e build Next.js superati.
- **56 XCTest Linux**, build Darwin e installazione USB verificata.
- **28 controlli interni iPhone**; sei controlli UI Mostra/Nascondi in chiaro/scuro.
- Bootstrap nativo osservato con risposta 200 dopo ripristino dell'avvio normale.

Fonti: [bootstrap M1](evidence/ios-m1-native-feed-2026-10-27.json),
[avvisi](evidence/ios-m1-content-warning-2026-10-27.json),
[salvataggio sessione](evidence/ios-m1-session-storage-2026-10-27.json).
I conteggi appartengono ai rapporti e non sostituiscono una nuova esecuzione.

## Chiusura M1: lavoro immediato

- [x] PhotosPicker: selezione, annullamento, sostituzione e rimozione, confermate dall’utente.
- [x] VoiceOver in Feed e Profilo confermato dall’utente.
- [x] Contrasto del titolo Profilo corretto con colore semantico label. Campioni visibili: minimo 18,82:1 in chiaro e 17,01:1 in scuro.
- [x] Dynamic Type massimo reale (slider 1,0), cattura ispezionata: testo ingrandito e a capo nella lista scorrevole. Preferenze e avvio normale ripristinati.
- [x] Rilievi Apple residui motivati come artefatti strumentali/fixture nel [rapporto finale](evidence/ios-m1-accessibility-resolution-2026-10-27.json), senza convertire i vecchi audit in “passed”.
- [x] M1 accettata per lo sviluppo successivo; nessuna certificazione completa o distribuzione pubblica implicita.

Il setter ora conserva tipo slider e tacche reali del device, tiene aperta la
connessione proprietaria dell’override e verifica applicazione/ripristino.
Tre regressioni Python incluse in CI e nel comando M1, cinque contratti runner
superati. Build Darwin e installazione USB Verifying 100% della correzione colore.

La paginazione sintetica 40 → 80 → 85 sul telefono e i controlli degli avvisi
sono già documentati. Non riaprire indiscriminatamente tutte le verifiche storiche.
Il picker personale non va attraversato con scansioni AX o automazioni: la prova
rimane manuale. I collaudi automatici usano solo fixture interne riconoscibili.

## Contratti già presenti

`native/auth/*`, `GET /api/native/bootstrap`, `GET /api/posts`,
`GET /api/profile/posts`, `GET /api/media`, `POST /api/native/post` e
`POST /api/native/upload` hanno già il supporto necessario a M1.
Il bootstrap M1 è deliberatamente ristretto: non ampliarlo per caricare tutte
le future funzioni. L'archivio proprio usa un cursore composto data/UUID.

Preservare bearer verificato, MFA e RLS, nessun fallback cookie con Authorization
invalido, Origin sulle scritture web, refresh single-flight, epoch della sessione,
Keychain e stato MFA pendente. HTTP effimero senza cookie/cache persistente,
media privati solo in RAM; nessun retry automatico delle scritture ambigue.

## Ambiente e regole di ripresa

Linux, SwiftPM e xtool; build da `ios/` con `xtool dev build`. Il runner Linux
con shim Combine, i test crypto e il runner Darwin/SwiftUI sono prove distinte.
Nessun ricorso al simulatore iOS su Linux o reinstallazione della toolchain.

Backend corrente: servizio utente `sn-ios-dev` su Wi-Fi autorizzato,
`192.168.1.251:3000`; app reinstallata con Verifying 100%. Vedi
[ripristino rete](evidence/ios-network-recovery-2026-10-27.md).
L’indirizzo è un dato della sessione, da ricontrollare, non un IP fisso.
Non cambiare rete, firewall, endpoint o configurazioni cloud per effetto di un piano.
Lo sviluppo iOS non autorizza distribuzione pubblica, spesa o attivazione federata.

## Ordine delle fonti

1. Questo stato per orientamento e prossimo passo.
2. `ios/README.md` e rapporti datati per comandi, ambiente ed evidenze concrete.
3. [Piano nativo](PIANO-APP-NATIVA.md) per invarianti e tappe;
   [piano M2](PIANO-IOS-M2.md) per il nuovo incremento.
4. Sezioni storiche del manuale, roadmap e brief come contesto, non stato corrente.

A ogni nuova sessione leggere [PROSSIMA-SESSIONE.md](PROSSIMA-SESSIONE.md).
Aggiornare questo file quando cambia lo stato, senza duplicare interi verbali
negli altri documenti. Stime verbali di durata non sono scadenze o evidenze.

## Incremento M2.1 — contratto di lettura

`GET /api/native/stories` implementato con bearer/MFA/RLS, solo autori propri o
seguiti accettati, scadenza attiva, pagine 40+1 e cursore data/UUID. Il flag viewed
legge soltanto ricevute del chiamante. Nessuna scrittura o ampliamento bootstrap.
Stato/server e test non significano player implementato o verificato su iPhone.
Modelli, stato e player foto ora implementati in SwiftUI. Timer cinque secondi
solo dopo foto pronta e avviso accettato; pausa/pressione/background/VoiceOver
fermano l’avanzamento. Scadenza rimuove contenuto e impedisce nuovi download.
Sequenza congelata all’apertura, comandi nativi e stato storie separato dal feed.
Logout elimina le storie e scarta risposte precedenti. Nessuna ricevuta scritta.

68 XCTest Linux e build/installazione Darwin verificati; 56 controlli sintetici iPhone
Mostra/Nascondi, nessun prefetch oltre gli avvisi e avanzamento, chiaro/scuro.
Testo massimo applicato con readback e ripristinato. Rapporto finale M2 in
`docs/evidence/ios-m2-player-2026-10-27.json` (prove realmente eseguite).

M2.1 accettata dal proprietario a fine sessione. L’ascolto VoiceOver del nuovo
player non è attestato come prova eseguita: l’accettazione supera il gate per lo
sviluppo successivo senza riscrivere il rapporto tecnico. Nessuna storia pubblicata nel cloud.
M2.2 (composer foto), M2.3 (video) e M2.4 (ricevute/viewer) restano successivi.
