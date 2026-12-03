# SN per iOS: SwiftUI e xtool

## Ripristino connessione — 3 dicembre 2026

`sn-ios-dev` era fermo; riavviato sull’indirizzo Wi-Fi corrente
`192.168.1.251:3000`. Verifica dal computer: bootstrap senza bearer restituisce
401. Per ricontrollare: `systemctl --user status sn-ios-dev` e
`curl http://<IP-Wi-Fi>:3000/api/native/bootstrap` (401 atteso). L’unità è
transitoria e non sopravvive al logout/riavvio.

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3 è implementata. Restano i collaudi con account reali. [Stato e verifiche](../docs/STATO-IOS.md) · [Ripresa](../docs/PROSSIMA-SESSIONE.md)
<!-- sn-ios-context:end -->

## Collaudo M3 — 3 dicembre 2026

Dopo la build e l’installazione, usare
`/home/fra/pymobile3-venv/bin/python scripts/check-ios-person.py --m3 --output /tmp/sn-m3-iphone`.
Le prove usano soltanto fixture interne e ripristinano l’avvio normale.
[Contratto e verifiche](../docs/evidence/ios-m3-chiusura-2026-12-03.md).

## Notifiche e menzioni — 3 dicembre 2026

Percorsi su iPhone: Profilo → Notifiche → Preferenze menzioni e Feed →
Commenti → Rispondi. La verifica
locale usa `bash scripts/check-ios-session.sh`; compilazione Darwin con
`xtool dev build` da `ios/`. Le prove iPhone e Supabase per questo incremento
sono documentate nel [verbale M3](../docs/evidence/ios-m3-chiusura-2026-12-03.md)
con i collaudi ancora aperti.

## Verifica della chat diretta — 2 dicembre 2026

Eseguire `bash scripts/check-ios-session.sh` dalla radice e `xtool dev build`
da `ios/`. Dopo l’installazione USB, eseguire
`scripts/check-ios-person.py --chat-thread --output /tmp/sn-chat-ui` con il
Python del venv pymobiledevice3. Le opzioni `--case chat-compose` e
`--case chat-manage` isolano rispettivamente invio e recupero foto oppure
orari, timer ed eliminazione per sé. Il runner usa dati sintetici e ripristina
tema e avvio normale. [Stato e verifiche](../docs/STATO-IOS.md).

## Compositore avanzato — 26 novembre 2026

Carousel, sondaggi e apertura collaborazioni/inviti implementati. Contratto,
prove, installazione e limiti nel
[verbale corrente](../docs/evidence/ios-advanced-publishing-2026-11-26.md).
Stato autorevole e prossimo incremento in [STATO-IOS.md](../docs/STATO-IOS.md).

Runner USB: solo fixture sintetiche riconoscibili, nessuna galleria o scrittura
cloud. Ogni esecuzione ripristina tema, testo e avvio normale nel finally:

```bash
/home/fra/pymobile3-venv/bin/python scripts/check-ios-advanced-composer.py --mode carousel --output .impeccable/review/advanced-carousel
/home/fra/pymobile3-venv/bin/python scripts/check-ios-advanced-composer.py --mode poll --output .impeccable/review/advanced-poll
/home/fra/pymobile3-venv/bin/python scripts/check-ios-advanced-composer.py --mode collaboration --output .impeccable/review/advanced-collaboration
/home/fra/pymobile3-venv/bin/python scripts/check-ios-advanced-composer.py --mode lost --output .impeccable/review/advanced-lost
```

Comandi dalla root del repository, dopo build/installazione secondo le procedure
esistenti. Il retry del runner riguarda solo il primo avvio locale senza alcun
input, mai una pubblicazione. I verbali seguenti restano storici.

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
[verbale relazioni](../docs/evidence/ios-relationships-2026-11-26.md).
VoiceOver del precedente incremento confermato; nessun nuovo ascolto manuale
sui controlli di relazione o test multi-account cloud attestato. Quota residua
non osservabile. Nessun deploy pubblico o invio reale di follow dall’agente.
Prossimo singolo incremento: contratto della gestione globale dei blocchi senza
bypass RLS, poi M3.2 dettaglio post/commenti. Non dichiarare chiusa la parità iOS.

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
[verbale M3.1](../docs/evidence/ios-person-profile-2026-11-26.md).

Prossimo singolo incremento: M3.1 relazioni/follow con richieste e annullamento,
prima definendo operazioni esplicite senza retry delle scritture ambigue.
Restano distinti VoiceOver manuale del nuovo flusso e viewer M2 multi-account cloud.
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
Verifiche e prossimo passo: [incremento profilo](../docs/evidence/ios-profile-edit-2026-11-24.md).
Quota residua del servizio non osservabile. Nessun deploy o cambiamento cloud.

### Comandi correnti di build e installazione

Dalla root: build con `cd ios` e `xtool dev build`, poi tornare alla root.
Per installare la build già compilata:

```bash
/tmp/sn-xtool124/squashfs-root/AppRun install --usb ios/xtool/SN.app
```

Se serve accesso Apple: eseguire localmente
`/tmp/sn-xtool124/squashfs-root/AppRun auth login`. La copia in `/tmp` può
scomparire dopo il riavvio: release, checksum e ripristino sono documentati
nella sezione Ambiente e build M2.2 sotto. Conservare SDK/header di compilazione.
Una pausa dopo Installing 100% non equivale a successo: attendere Verifying 100%.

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


## Video e viewer M2.3/M2.4 — 21 novembre 2026

Implementazione sezioni 5–6 del piano M2: MP4 H.264 fino a 20 s/20 MB,
sorgente entro 64 MiB, preparazione cancellabile e metadati rimossi. AVPlayer
legge un temporaneo privato con protezione completa, eliminato quando non serve;
background conserva solo la posizione e riprende dopo nuova verifica RLS.
Ricevuta dopo effettiva visibilità/consenso, viewer riservati e paginati; controllo
visibilità all'apertura/foreground e ogni 15 s. Nessun URL pubblico per AVPlayer.

82 XCTest Linux, 213 test server/regole, build web/Darwin riusciti. Build
conclusiva installata, Verifying 100%; prove e limiti in [stato](../docs/STATO-IOS.md)
e [matrice M2](../docs/IOS-M2-VERIFICA.md). Le prove UI video (80) e fuori schermo
(28) usano soltanto fixture .invalid e ripristinano app normale e preferenze.
Comando nuovo con Python pymobiledevice3: `scripts/check-ios-m2-video.py`;
flag `--offscreen` per il caso media caricato ma non visibile. Diagnostica
interna estesa in `scripts/check-ios-probe.py` (50 controlli superati). Regressione
foto: 28 controlli per tema e 56 composer superati; avvio normale e preferenze
ripristinati. Picker personale mai automatizzato.
Flusso video confermato dal proprietario dopo il fix descritto sopra. Restano
prove specifiche audio/pausa/background, VoiceOver e viewer reali multi-account.


## Ambiente e build M2.2 — 21 novembre 2026

Composer storia foto e adapter `POST /api/native/story` implementati.
75 XCTest Linux, 206 test web/server, lint/typecheck e build Next riusciti;
la prima build Next è stata interrotta da un avviso sicurezza, la ripetizione è
riuscita senza aggiornare dipendenze. Build Darwin riuscita con Swift 6.4.2.
Stato funzionale e gate in [STATO-IOS.md](../docs/STATO-IOS.md).

Riparazioni locali effettuate:
- `xtool sdk status` inizialmente “Not installed”; registrato l'SDK già in cache
  con `xtool sdk install`, senza scaricare/rifare Xcode.
- L'installer ha copiato header del Clang di sistema 23, incompatibili con il
  compilatore Swift LLVM 21 (errori arm_neon.h). Nell'SDK installato gli header
  sono ora quelli di `/usr/lib/swift/usr/lib/clang/21/include`; gli originali
  sono conservati in `include-system-clang23` nella stessa directory dell'SDK.
  Cache precedente spostata in `/tmp/sn-m22-build-before-header-repair`.
- `ios/Package.swift` abilita esplicitamente cross-import-overlays: il percorso
  SwiftBuild del vecchio xtool non trasmetteva il flag presente nel toolset classico.
  PhotosPickerItem è nuovamente compilabile.
- Su autorizzazione del proprietario: `python scripts/prepare-ios-dev.py --host
  192.168.1.14`; backend attivo e endpoint native/stories senza bearer risponde 401.

L'installazione iniziale è fallita con sessione Apple scaduta; il proprietario
ha completato il login con la copia ufficiale separata
`/tmp/sn-xtool124/squashfs-root/AppRun` (1.24.0). AppImage verificata con SHA-256
`dbfd9d7216f077c84c171b688c4173c37c23ca76bf7fd185d1a9ae8a53dab59f`.
La [release upstream](https://github.com/xtool-org/xtool/releases/tag/1.24.0)
corregge una causa dei 503. Nessuna credenziale letta o richiesta in chat.

Installazione con `/tmp/sn-xtool124/squashfs-root/AppRun install --usb
  ios/xtool/SN.app`: Verifying 100%, exit 0. Primo provisioning 409 superato
al secondo tentativo. DeveloperDiskImage montato con il Python pymobiledevice3
(`mounter auto-mount`) prima delle prove; primo avvio transitorio fallito,
avvio normale e prove successive riusciti.

`scripts/check-ios-probe.py`: 32 controlli interni iPhone superati.
`scripts/check-ios-m2-composer.py`: 56 controlli finali chiaro/scuro superati,
scarto senza pubblicazione, un upload/un invio sintetico, refresh delle storie,
massimo testo verificato e ripristinato. Corretto un problema reale: la sheet
ospitata nella sezione List si chiudeva al cambio Dynamic Type; ora è nel Feed.
Le prime prove OCR si fermavano su spazi, parole ripetute e testi di sistema;
il runner usa ritagli/canali per i controlli, soltanto dopo il marcatore fixture.
Catture sintetiche ispezionate; tema, testo e avvio normale ripristinati.
Nessuna galleria personale o scrittura cloud automatica.

Prova reale confermata dal proprietario: ha ripristinato Supabase, sospeso
per inattività, poi ha pubblicato la storia foto ed è riuscito a vederla nel
player. Il 503 auth_unavailable era riproducibile con refresh sintetico;
Safari raggiungeva il backend, UFW inattivo e permesso Rete locale attivo.
Ripristino cloud effettuato dal proprietario, nessuna configurazione privata
letta o modificata dall’agente. M2.2 chiusa per lo sviluppo successivo:
prossimo incremento M2.3 video. VoiceOver specifico e matrice reale completa
non attestati dalla sola conferma di pubblicazione/visione.
[Rapporto M2.2](../docs/evidence/ios-m2-composer-2026-11-21.json).


## Accettazione del proprietario — 27 ottobre 2026, fine sessione

Il proprietario ha chiesto: «consideralo funzionante, aggiorna i file .md, i push e fermati».
M2.1 è quindi accettata come funzionante per proseguire lo sviluppo. Questa è
un’accettazione esplicita del proprietario: non attesta un nuovo ascolto VoiceOver,
un nuovo audit o una nuova esecuzione dei test. Il rapporto tecnico conserva i
limiti originali. Sessione fermata dopo aggiornamento documentale e push.
Prossimo incremento alla ripresa: **M2.2 — pubblicazione storie foto**.



## Player foto M2.1 — 27 ottobre sera

Elenco e player SwiftUI installati: stato separato, avvisi prima del download,
timer dopo foto pronta, pausa/pressione, stop background e avanzamento automatico
disattivato con VoiceOver. Sequenza congelata e scadenza gestita; nessuna scrittura
di visualizzazioni o pubblicazione. 68 XCTest Linux superati e build Darwin;
56 controlli sintetici iPhone in chiaro/scuro, Mostra/Nascondi, timer e privacy del
prefetch. Testo massimo verificato, preferenze e avvio normale ripristinati.
Resta ascolto VoiceOver sul nuovo player: M2.1 non dichiarata integralmente chiusa.

Comando device (Python del venv pymobiledevice3):
`scripts/check-ios-m2-player.py --output .impeccable/review/m2-player`.
Rileva automaticamente la build, usa esclusivamente fixture interne e ripristina
l’app normale. Non apre la galleria né scrive storie cloud. Evidenza sintetica:
`docs/evidence/ios-m2-player-2026-10-27.json`; screenshot locali esclusi da Git.
Le sezioni sotto descrivono i precedenti incrementi.

## Primo incremento M2.1 — lettura server

Disponibile GET /api/native/stories: bearer/MFA/RLS, storie attive proprie e dei
seguiti, paginazione 40+1 con data/UUID, solo flag di lettura del chiamante.
Bootstrap M1 invariato; nessuna nuova migrazione, scrittura o operazione cloud.
Player e modelli Swift restano il prossimo incremento. Contratto e limiti nel
piano M2 e in STATO-IOS.md; non considerare completata M2.1.

## Chiusura M1 — verifica finale del 27 ottobre sera

Risolto il controllo del testo massimo: tipo slider reale e connessione AX mantenuta
aperta fino al ripristino. Tre regressioni Python, cinque contratti runner riusciti;
build Darwin e installazione USB Verifying 100%. Titolo «I tuoi post» ora usa label
semantico: campioni misurati almeno 18,82:1 in chiaro e 17,01:1 in scuro. Testo
massimo applicato (readback 1,0), cattura iPhone ispezionata; lista si ridimensiona e
va a capo. Preferenze e avvio normale ripristinati. Picker e VoiceOver confermati
dall’utente. M1 accettata per lo sviluppo di M2.1.

I rilievi Apple residui restano nei rapporti originali: colori/rettangoli non
corrispondenti ai glifi visibili e banner DEBUG che non esiste nell’app normale.
Motivazioni e limiti nel rapporto `ios-m1-accessibility-resolution-2026-10-27.json`
in docs/evidence. Nessun audit certificato o rilascio pubblico implicito.
Le note sotto conservano gli esiti precedenti come cronologia.

## Consolidamento serale del 27 ottobre 2026

Picker (selezione, annullamento, sostituzione, rimozione) e VoiceOver in Feed e
Profilo confermati dall’utente sulla build Wi-Fi. Corrette due regressioni: errori
Profilo superati da una pubblicazione e retry di una lettura già cancellata
durante il refresh condiviso. 59 XCTest Linux, build Darwin, installazione USB
Verifying 100% e 28 controlli interni iPhone riusciti; avvio normale ripristinato.

Audit contrasto ancora con rilievi; il setter del testo massimo è ignorato dal
sistema, accertato con readback. Il runner ora interrompe quella prova se il
valore non è applicato. M1 resta aperta, M2 non iniziata. Dettagli correnti in
[STATO-IOS.md](../docs/STATO-IOS.md).


## Consolidamento del 27 ottobre 2026

### Riprova finale riuscita — installazione e avvisi

La build finale del pulsante 44pt è ora installata: `xtool dev run --usb`,
Verifying 100%, exit 0. Ventotto controlli interni e sei controlli UI
Mostra/Nascondi in chiaro/scuro superati sull’iPhone. Impostazioni e avvio normale
ripristinati automaticamente. Superato il precedente limite di installazione;
rapporto aggiornato in `docs/evidence/ios-m1-content-warning-2026-10-27.json`.

Prima della riprova: connessione Apple chiusa durante lettura certificati;
poi trovato `usbmuxd` failed/core-dump. Riavviato il servizio, telefono nuovamente
rilevato, installazione completata senza modificare toolchain o account.
Non è una diagnosi della causa del crash. Wi-Fi autorizzato dall’utente per
provisioning/push dopo disattivazione dell’hotspot; installazione e prove via USB.
Backend ed endpoint dell’app conservati sull’hotspot, nessuno spostamento sulla
rete Wi-Fi. Picker e ascolto VoiceOver restano distinti da queste fixture.

### Avvisi: rivelazione reversibile e prova automatica

I post con avviso offrono ora Mostra/Nascondi contenuto; l’avviso resta leggibile
dopo la rivelazione e una sua modifica richiude il contenuto. Pulsante nativo
con area minima esplicita di 44 punti, senza rendere cliccabile tutto il post.

Prova automatica sull’iPhone in chiaro/scuro: contenuto inizialmente nascosto,
mostrato e nuovamente nascosto. Sei controlli UI superati, marker fixture
verificato prima di ogni tocco; nessun attraversamento AX, selettore foto,
contenuto personale o post cloud. Impostazioni e avvio normale ripristinati.
Il comando M1 con --auth-ui include anche questa prova; cinque contratti runner,
56 XCTest Linux e build Darwin superati. CI del bootstrap nativo verde.

Limite del tentativo precedente (superato dalla riprova sopra): Mostra/Nascondi è verificato sulla build installata;
il successivo spostamento della frame 44pt dentro l’etichetta è compilato, ma
l’installer è rimasto al trasferimento 100% senza Verifying. Interrotto senza
attestare l’installazione finale. Rapporto:
`docs/evidence/ios-m1-content-warning-2026-10-27.json`.
Picker e ascolto VoiceOver restano gate manuali distinti; M1 non dichiarata chiusa.

### Bootstrap nativo limitato a M1

L’app usa ora `GET /api/native/bootstrap`, bearer obbligatorio anche se esistono
cookie, MFA e RLS del chiamante. `lib/server/native-feed.ts` legge soltanto
profili, post/media/legami alle cerchie e follow propri: tre query, colonne
esplicite, nessun client amministrativo. Non interroga chat, notifiche, eventi,
moderazione o federazione. Ordine data/UUID, limite 40, scadenze e cursore
composto conservati. I legami alle cerchie sono incorporati in ogni post.
Il vecchio bootstrap web/cookie e le vecchie build restano compatibili.

Verifica completa `npm run check`: lint/typecheck, 193 test e build Next.js
superati. 56 XCTest Linux e build Darwin superati; installazione USB verificata,
28 controlli interni iPhone superati. Dopo il ripristino dell’avvio normale:
refresh 200 e nuovo bootstrap 200 in 3,1 s nei log. È una singola osservazione,
non una misura comparativa dell’aumento di velocità.
Evidenza: `docs/evidence/ios-m1-native-feed-2026-10-27.json`.
Nessuna migrazione o modifica cloud; i gate manuali M1 restano distinti.

### Pubblicazione e aggiornamento feed concorrenti

Una lettura feed o pagina iniziata prima di una pubblicazione non può più
sostituire lo snapshot corrente né nascondere il nuovo post. Dopo un invio
riuscito, il completamento della vecchia lettura avvia una sola rilettura del
bootstrap; nessun retry della scrittura. Errori transitori superati vengono
scartati, rifiuti definitivi della sessione continuano a causare il logout.
Regressione iniziale riprodotta; 56 XCTest Linux e build Darwin superati,
con casi refresh, paginazione, errore tardivo e sessione invalidata.

### Errori di salvataggio sessione visibili e recuperabili

Un errore Keychain non viene più ignorato: i token correnti restano in RAM e
l’app mostra un avviso nelle sezioni native, conservando navigazione e composer.
Riprova salva solo la coppia attuale, inclusa l’eventuale MFA in attesa, senza
login o refresh. Il ritorno in primo piano ritenta automaticamente una volta;
un salvataggio riuscito o il logout eliminano l’avviso. Un fallimento non
diventa errore di rete e non cancella il record precedente.

53 XCTest Linux, contratti, test server, typecheck/lint e build Darwin superati.
Comando unico con installazione USB, diagnostica interna e sei schermate
sintetiche completato. Il primo installer foto si era fermato dopo il trasferimento
senza verifica: interrotto, non attestato come riuscito; il successivo ha verificato
100%. Ventotto controlli iPhone superati, inclusi preparazione foto fuori UI,
cancellazione, MFA e salvataggio simulato fallito. Avviso spostato da un inset
globale alle liste dopo il controllo visivo; build finale reinstallata e catture
chiare/scure confermate. Evidenza:
`docs/evidence/ios-m1-session-storage-2026-10-27.json`.
Nessun dato personale, galleria o nuova scrittura cloud nelle prove.

### Arresto completo delle verifiche scadute

Il collaudo M1 avvia ogni fase in un gruppo di processi dedicato. Timeout o
interruzione terminano anche i processi figli, evitando compilatori/installatori
rimasti in background. Cinque regressioni del runner superate, inclusa una
prova reale con un figlio che ignora SIGTERM; nessun device coinvolto.

### Un solo comando per collaudo, installazione e diagnostica

Con il Python del venv pymobiledevice3:
`scripts/check-ios-m1.py --install-interface enp8s0f3u1c4i2 --probe --auth-ui`.
Prima esegue tutti i controlli locali e la build; solo dopo prepara l’interfaccia
indicata e installa via USB. Solo un’installazione verificata consente di
avviare diagnostica interna e catture sintetiche login/MFA.
Quattro regressioni offline verificano ordine, arresto al primo errore e
assenza di installazione/device nel comando senza flag. Incluse nella CI e
nel collaudo M1. Il comando predefinito resta esclusivamente locale.

### Trasporto HTTP effimero

APIClient usa per impostazione predefinita una URLSession effimera, senza URLCache,
cookie storage o salvataggio cookie. Anche una risposta priva di no-store non
attiva la cache HTTP dell’app. Bearer, policy della singola richiesta e cache
media RAM restano invariati. Il test prima del fix rilevava cache/cookie storage
nella sessione condivisa; 50 XCTest Linux e build Darwin superati dopo il cambio.
Il trasporto sintetico iniettato resta disponibile per i test.

### Preparazione foto fuori dall’interfaccia

Ridimensionamento e ricodifica JPEG ora avvengono in un task separato;
solo i byte JPEG ritornano al composer. La cancellazione si propaga al worker
e una selezione superata continua a essere scartata tramite revisione.
Limiti invariati: sorgente 32 MiB, lato massimo 1600, JPEG 3 MiB senza
metadati originali. 49 XCTest Linux e build Darwin superati.
Aggiunti controlli iPhone per dati non immagine e preparazione cancellata;
la loro esecuzione resta da registrare dopo installazione verificata.

### MFA: uscita, incolla e collaudo UI senza dati personali

La verifica in attesa offre «Torna all’accesso» con revoca standard e pulizia
del marcatore locale. Il codice accetta sei cifre ASCII e spazi esterni da incolla;
formati incompleti/non numerici non generano richieste. Il server verifica sempre
il codice. 49 XCTest Linux, contratti, test server, typecheck/lint e build Darwin
superati; installazione USB Verifying 100%.

Fixture DEBUG login/MFA solo in memoria con trasporto riservato `.invalid`.
`scripts/check-ios-auth-ui.py` (Python pymobiledevice3) cattura quattro schermate
sintetiche chiare/scure, conferma marker e stato reale via OCR e ripristina tema,
testo e avvio normale. Nessun input, attraversamento AX o accesso alla galleria.
Catture ispezionate; rapporto `docs/evidence/ios-m1-auth-ui-2026-10-27.json`.
Non equivale all’ascolto VoiceOver o al collaudo MFA di un account reale.
Il marker DEBUG di stato evita di usare placeholder a basso contrasto come
segnale OCR; le catture restano escluse da Git.

### Nuovo accesso durante una lettura precedente

Il logout libera immediatamente gli stati di caricamento feed/paginazione.
Le risposte tardive non possono sbloccare i controlli della sessione successiva.
Riprodotto un accesso che salvava i token ma restava sulla schermata login perché
il vecchio bootstrap teneva occupata la verifica. Ora la nuova sessione carica
subito il feed senza aspettare la vecchia richiesta. 46 XCTest Linux e build
Darwin superati; API e cloud invariati.

### Rinnovi concorrenti dopo nuovo accesso

Un rinnovo tardivo, riuscito o fallito, non può più cancellare il riferimento
al rinnovo in corso della nuova sessione. Due scenari riprodotti prima del fix:
una terza richiesta avviava un rinnovo duplicato. Il completamento ora libera
solo il lavoro appartenente alla propria epoch. 45 XCTest Linux superati;
build Darwin verificata. Nessuna modifica API/cloud.

Verifica finale: 44 XCTest Linux, 18 contratti modelli, 77 test server/regole,
typecheck, lint e build Darwin superati; sette test rete dopo il nuovo vincolo.
Installazione USB Verifying 100%, exit 0. Venti controlli sintetici interni
superati sull'iPhone e avvio normale ripristinato automaticamente:
`docs/evidence/ios-m1-usb-2026-10-27.json` (dal README: `../docs/evidence/`).
Nessun accesso alla galleria o scrittura di post cloud. Route finale soltanto
hotspot USB. Picker reale, audit accessibilità e ascolto VoiceOver restano aperti.

Il preparatore accetta ora `--interface enp8s0f3u1c4i2` per vincolare
rilevamento e `--host` all'interfaccia USB: nessun fallback al Wi-Fi se manca
o è inattiva. Sette regressioni offline superate; diagnostica reale USB pronta.
Comando completo: `python scripts/prepare-ios-dev.py --interface enp8s0f3u1c4i2 --install`.
Non modifica automaticamente rete o firewall.

Una risposta bootstrap 401 della sessione precedente non può più rinnovare la
sessione creata da un nuovo login. Bootstrap riusa la lettura protetta con epoch
catturata; il rinnovo controlla l'epoch prima di avviare richieste. Regressione
riprodotta prima del fix (un refresh indebito), poi verificata nel runner Linux.
Rete di questa sessione: Wi-Fi disconnesso su richiesta, hotspot USB
`172.20.10.3:3000`; endpoint e ATS riallineati. Non chiude i gate manuali M1.


Aggiornato al 27 ottobre 2026: M1 installata via USB, backend sull’hotspot USB; collaudo runtime esteso aperto.
Il client nativo usa le API SN; backend Next.js e Supabase restano condivisi con il sito.

## Automazione del 26 ottobre 2026

Keychain: i token esistenti vengono aggiornati con `SecItemUpdate`; `SecItemAdd`
è usato solo per un record assente. Eliminata la cancellazione preventiva che
poteva perdere il vecchio record se il nuovo salvataggio falliva. Accessibilità
`WhenUnlockedThisDeviceOnly` invariata. Build Darwin e installazione USB con
Verifying 100% superate. Venti controlli interni superati su iPhone, incluse
modifica del record con metadato MFA e rotazione successiva senza quel metadato.
Evidenza: `../docs/evidence/ios-m1-keychain-2026-10-26.json`.

Diagnostica interna automatica: con il Python del venv pymobiledevice3 eseguire
`scripts/check-ios-probe.py`, oppure `scripts/check-ios-m1.py --probe` per
includere i controlli locali. Individua la build SN installata, avvia soltanto
fixture interne e recupera esclusivamente il rapporto sintetico noto dal suo
container DEBUG. Un ID univoco impedisce di accettare risultati vecchi. Nessuna
scansione AX, HID, screenshot o accesso alla galleria. Avvio normale ripristinato.
La prova Keychain non equivale al collaudo completo di login/MFA su account reale.

Ripristino MFA: il riferimento al fattore in attesa è ora salvato insieme ai token
nel Keychain (`pending_mfa_factor_id`, opzionale). Alla riapertura si torna al
codice MFA senza leggere il feed; il token scaduto viene rinnovato prima di un
solo invio del codice. Errore rete conserva la verifica, rifiuto definitivo del
refresh torna al login. Il marcatore sparisce dopo MFA riuscita/logout.
Formato additivo: i token precedenti si leggono senza migrazione distruttiva;
le vecchie build ignorano il nuovo campo ma non sanno ripristinare la verifica.
Cinque regressioni sintetiche coprono riapertura, scadenza, rete, codice rifiutato
e sessione invalida; tre controlli modelli verificano compatibilità e roundtrip.
Nessun cambio alle API o al cloud; runtime su iPhone ancora da verificare.
Risultati locali finali di questo incremento: 43 XCTest, 18 controlli modelli,
77 test server/regole, 5 regressioni rete, typecheck/lint e build Darwin superati.
Il percorso MFA completo sul device resta distinto dal test Keychain appena svolto.

Confine delle prove sul dispositivo: non usare la scansione AX `iter_elements`
nel selettore foto o in altre superfici personali di sistema. L'avanzamento del
focus può scorrere la galleria. Tentativo di prova picker interrotto su richiesta
dell'utente; automazione rimossa, nessuna foto selezionata/caricata o salvata.
App ripristinata all'avvio normale. Le prove automatiche restano sulle fixture
interne; il picker reale resta un controllo manuale distinto.

Incrementi del 26 ottobre installati via USB: Verifying 100%, exit 0, con il
comando `prepare-ios-dev.py --install`. Provato anche arresto del backend e
successiva preparazione automatica: servizio riavviato e bootstrap 401 verificato.

Autenticazione concorrente: login e MFA condividono un blocco degli invii,
con indicatore di attesa nativo. Un esito arrivato dopo logout non salva token,
non riapre la sessione e non modifica gli errori; in caso di successo tenta la
revoca della sessione appena ottenuta. La revoca resta best effort in assenza di
rete, come il logout standard; non equivale a revoca istantanea dei JWT.
Tre regressioni hanno riprodotto i rientri/errori tardivi prima del fix; un altro
test copre invii ripetuti login/MFA e sblocco dopo errore, senza richieste cloud.
38 XCTest Linux, 15 contratti, 77 test server e 5 test rete superati;
typecheck, lint, build Darwin e detector delle due viste senza rilievi.

Risposte non leggibili: gli errori di decodifica HTTP ora hanno codice locale
`invalid_response` e un messaggio distinto dalla connessione assente. Sessione,
feed e cursore restano conservati, nessun refresh o retry automatico; un esito
di scrittura non decodificabile resta ambiguo. Due regressioni sul client HTTP
reale hanno riprodotto il problema prima della correzione.
Collaudo dopo la correzione: 34 XCTest Linux, 15 controlli modelli, 77 test server,
5 regressioni rete, typecheck, lint e build Darwin superati. Installazione device
di questo incremento ancora distinta dalla compilazione.

Preparazione automatica ambiente: `python scripts/prepare-ios-dev.py` riusa l'IP
privato configurato se ancora assegnato, altrimenti sceglie l'unico IP privato
sull'interfaccia di default. Aggiorna soltanto base URL ed eccezione ATS, avvia o
riallinea il servizio di questo checkout e verifica bootstrap 401 senza token.
`--check` è diagnostico; `--install` aggiunge build/firma/installazione USB e
richiede Verifying 100%. `--host` risolve reti ambigue con un IP privato assegnato.
Nessuna modifica a firewall, router, rete o cloud. Il servizio resta transitorio:
dopo riavvio del computer eseguire nuovamente il comando. Cinque regressioni
offline coprono cambio DHCP, reti ambigue, IP non assegnati e preservazione ATS;
eseguite anche in CI e nel collaudo unico M1.

Ripristino connessione nella stessa giornata: il servizio transitorio non era
più presente e il DHCP aveva assegnato al computer `192.168.1.251`, mentre l'app
puntava ancora a `192.168.1.9`. Allineati base URL ed eccezione ATS al nuovo IP;
riavviato `sn-ios-dev` vincolato a `192.168.1.251:3000`. Bootstrap locale senza
token: 401 in circa 2 secondi, servizio attivo. Questo controllo prova la risposta
del backend dal computer, non il percorso autenticato dal telefono.
I comandi e indirizzi `.9` sotto sono storici: verificare sempre l'IP corrente.
Build Darwin superata; installazione USB completata con Verifying 100%, exit 0,
dopo conferma dell'utente che il telefono era sbloccato. App avviata via CoreDevice
senza flag di test. Log successivi: refresh 200, bootstrap 200 (2,2 s), media 200
(837 ms); percorso autenticato dal telefono nuovamente raggiungibile.

`python scripts/check-ios-m1.py` dalla root esegue in sequenza XCTest Linux,
contratti Swift, regressioni server M1, typecheck, lint e build Darwin. Ogni fase
ha un limite di 15 minuti; al primo errore termina con codice non zero. Output
breve, log e rapporto JSON in `.impeccable/review/m1-check-*/`, esclusi da Git.
Non installa l'app né scrive nel cloud. Per includere la UI dell'app DEBUG già
installata, usare il Python del venv pymobiledevice3 con
`--device-bundle '<bundle-firmato-SN>'`; richiede iPhone sbloccato e libero.

Esecuzione locale superata: 32 XCTest, 15 controlli modelli, 77 test server,
typecheck, lint completo e build Darwin. Audit ripetuto sull'iPhone senza
reinstallazione: ancora rilievi di contrasto e Dynamic Text, compreso il banner
DEBUG. Alcuni rettangoli/colori segnalati non coincidono con il testo visibile;
non sono stati ignorati né classificati automaticamente come falsi positivi.
[Rapporto sintetico](../docs/evidence/ios-m1-accessibility-2026-10-26.json).
Tema, dimensione testo e avvio normale ripristinati automaticamente. Picker
nativo e ascolto VoiceOver restano aperti; nessun avanzamento a M2.

## Consolidamento M1 del 24 ottobre — incrementi successivi

L'utente ha provato a pubblicare con avviso: invio riuscito; inizialmente foto e
riapertura segnalavano offline. Il riavvio dell'agente aveva spento il backend.
Dopo il riavvio del server l'utente conferma «ora funziona»; letture media 200 in
497–831 ms osservate. Non attribuire quell'errore a Storage o al protocollo native.

Il backend ora è il servizio utente transitorio `sn-ios-dev.service`, indipendente
dalla sessione dell'agente; si ferma al logout/reboot del computer, non è un deploy.
Comandi dalla root (l'indirizzo va ricontrollato):

```bash
systemd-run --user --unit=sn-ios-dev --collect --property=Restart=on-failure --working-directory="$PWD" "$(command -v node)" node_modules/next/dist/bin/next dev --hostname 192.168.1.9 --port 3000
systemctl --user status sn-ios-dev.service
journalctl --user -u sn-ios-dev.service -n 30 --no-pager
systemctl --user stop sn-ios-dev.service
```

**Incremento 1 — composer:** bozza solo RAM, revisione della selezione foto per
ignorare esiti tardivi e impedire invii durante la preparazione della nuova foto.
Sostituire/rimuovere azzera percorso caricato e descrizione; rimozione disponibile
anche durante caricamento/errore. Avvisi normalizzati prima del limite UTF-16,
messaggi di connessione validi sia su Wi-Fi sia su USB. 22 XCTest Linux e build
Darwin superati; nuova build non ancora installata a questo punto del registro.
Detector meccanico sulle due viste modificate: nessun rilievo. Screenshot USB
non disponibile (`screenshotr: Invalid service`); nessuna verifica visiva inventata.

**Incremento 2 — scritture e sessione:** upload/pubblicazione aggiornano offline e
recupero come le letture; un rifiuto definitivo della sessione cancella token e
dati locali, errori arrivati dopo logout vengono scartati. Una sola scrittura per
tentativo: nessun refresh+retry dopo un rifiuto. Timeout HTTP 408, 5xx e risposte
perse conservano il blocco del reinvio a esito incerto; rifiuti espliciti 4xx
(escluso 408) consentono correzione manuale. Casi di regressione riprodotti prima
del fix; **26 XCTest Linux e build Darwin superati**. Installazione finale ancora
da eseguire dopo il prossimo incremento.

**Incremento 3 — storico proprio:** il Profilo ora usa `GET /api/profile/posts`,
con query legata all'utente verificato e RLS. Pagine da 40 post ordinari non scaduti,
esclusi i post delle cerchie, ordine data/UUID e cursore composto per non perdere
post con lo stesso timestamp. Una riga di lookahead distingue la pagina finale.
Letture bearer/MFA senza fallback cookie quando Authorization è presente; il
percorso web a cookie resta disponibile. Nessun cambio schema o cloud.

Il tab ha caricamento, errore con Riprova, refresh, fine esplicita e cursore propri;
non dipende più dalla finestra del feed. Errori conservano l'archivio già letto;
logout elimina l'archivio e scarta risposte tardive. Una pubblicazione durante il
caricamento invalida la risposta vecchia e richiede una nuova lettura.

Verifiche finali: **30 XCTest Linux, 13 controlli modelli Swift, 75 test server e
regole**, typecheck, lint mirato e build Darwin superati. Il test pubblicazione
concorrente ha fallito prima della correzione e superato dopo. Tutti e tre gli
incrementi sono installati: `xtool dev run --usb`, Verifying 100%, exit 0.
L'utente conferma il tab Profilo funzionante sulla nuova build. Log del 24 ottobre:
refresh 200 (547 ms), bootstrap 200 (1689 ms), profile/posts 200 (400 ms) e media
200 (575–733 ms). È conferma del percorso reale su iPhone/Wi-Fi; paginazione
oltre 40 post e accessibilità sul device restano aperte.

## Ripresa del 24 ottobre 2026 — avvisi sui contenuti

Riprese le modifiche non committate del composer: ora è possibile aggiungere un
avviso facoltativo (massimo 160 unità UTF-16), obbligatoriamente non vuoto quando
attivato. Il valore passa a `native/post` tramite il contratto condiviso esistente;
il server lo normalizza e lo valida. Nessuna nuova API o migrazione. Annullare
richiede conferma anche quando la bozza contiene soltanto un avviso; rimuovere la
foto azzera la sua descrizione. Conservato il blocco del reinvio a esito incerto.

L'utente conferma app aperta e accesso funzionante all'inizio della sessione.
`xtool dev build` superato e `xtool dev run --usb` completato con **Verifying 100%,
exit 0** per la nuova build. Aprirla manualmente; pubblicazione con avviso e
rivelazione nel feed non ancora confermate sul telefono.

Verifiche del 24 ottobre: 18 XCTest Linux sul coordinatore reale (shim Combine,
non SwiftUI/Keychain), 10 controlli modelli Swift, 30 test server mirati e lint del
test modificato superati. I nuovi casi coprono trasporto dell'avviso, validazione
server oltre 160 caratteri e mancato retry automatico della pubblicazione.

**Rete corrente:** Wi-Fi autorizzato dall'utente, `wlo1` a `192.168.1.9/24`;
nessuna interfaccia hotspot USB attiva. `SNApiBaseURL` e ATS aggiornati a
`http://192.168.1.9:3000`. Backend avviato con
`npm exec next dev -- --hostname 192.168.1.9 --port 3000`.
UFW consente già 3000/tcp da `192.168.1.0/24`; nessuna regola modificata.
Bootstrap senza token dal computer: 401 in 1,20 secondi (prima richiesta), non
prova della raggiungibilità dal telefono. I paragrafi USB sotto sono storici.

Prossime prove: riaprire SN sulla stessa rete, inviare testo/foto con avviso,
verificare il contenuto nascosto e «Mostra contenuto», misurare primo download e
recupero offline. Paginazione su device, VoiceOver e Dynamic Type restano aperti.
M1 non dichiarata completamente collaudata; M2 non iniziata.

## Stato attuale e prossimo incremento

| Tappa | Stato | Evidenza |
| --- | --- | --- |
| M0 — sessione | Flussi principali funzionanti su iPhone: login, verifica sessione, rinnovo, logout/riapertura, recupero offline, MFA | Conferme dell'utente nella sessione del 15 ottobre; test server in `tests/native-auth.test.ts` |
| M0.5 — crypto 1:1 | Completata su iPhone con CryptoKit, in entrambe le direzioni web ↔ iPhone | [Rapporto](../docs/evidence/ios-crypto-interop-2026-10-15.json): 35 controlli, tre risposte su tre dispositivi, allegato verificato |
| M1 — feed, profilo, post con immagine | Implementato e installato via USB, collaudo runtime aperto | Contratto in [PIANO-APP-NATIVA.md](../docs/PIANO-APP-NATIVA.md) |
| XCTest sessione/HTTP/bozza | Ultimo consolidamento: 56 test Linux; runner Darwin/SwiftUI distinto | `bash scripts/check-ios-session.sh`; shim Combine e trasporto sintetico |
| M2 — storie native | Pianificata, non implementata; dopo chiusura gate M1 | [Piano M2](../docs/PIANO-IOS-M2.md) e [ripresa sessioni](../docs/PROSSIMA-SESSIONE.md) |

La versione 0.2 contiene feed cronologico con aggiornamento manuale, paginazione
esplicita, avvisi sui contenuti, lettura autenticata delle immagini, proprio profilo
e composizione di un post con una foto tramite PhotosPicker. Il profilo carica i
propri post ordinari con pagine indipendenti dal feed. Storie,
video, chat UI, interazioni e modifica profilo restano alle tappe successive.

Le scritture non vengono ritentate automaticamente. Una risposta di pubblicazione
persa blocca un secondo invio dal composer e chiede di controllare prima il feed.
Le immagini sono ridimensionate a 1600 pixel e ricodificate JPEG (limite 3 MiB),
senza inoltrare i metadati originali. L’upload conserva il percorso per evitare di
ricaricare la foto se una validazione del post viene rifiutata.

M0.5 resta completata: nessuna modifica ai vettori o al protocollo crypto.

Le conferme funzionali M0 non attestano tutti i casi concorrenti della matrice tecnica.
Login/MFA su iPhone dopo la migrazione database sono stati confermati nella prova M1
del 23 ottobre (vedi sotto). I test concorrenti locali non sostituiscono le prove
runtime su telefono né la verifica della revoca sul server.

## Ambiente e struttura

Swift 6.4.1 su Linux, SDK `darwin` (iPhoneOS 27.0), xtool commit
`f0a1f90efdbb0dc023e276ff529da92618da7a87`. Target minimo iOS 17; iPhone di prova
con iOS 27.0.1. Firma, installazione e runtime sono stati verificati.

- `Package.swift`, `xtool.yml`, `SN/`: app SwiftPM; `project.yml` è il precedente XcodeGen.
- `SN/Auth/`: Keychain token, single-flight refresh, epoch di logout e stato offline.
- `SN/Networking/`, `SN/Models/`, `SN/Views/`: API, modelli e schermate M0.
- `ChatCrypto/`: modulo 1:1 condiviso fra CryptoKit iOS e test Linux.
- `ChatCrypto/Package.resolved` e `Package.resolved`: lockfile da mantenere versionati.
- `SN/Diagnostics/CryptoProbeDiagnostics.swift`: rapporto sintetico DEBUG, senza rete.
- `SNTests/`: test sessione eseguibili su Linux tramite `SessionChecks`; runner Darwin ancora da verificare.

## Build e dispositivo

Dalla root del repository:

```bash
swift --version
swift sdk list
xtool --version
cd ios
xtool dev build
xtool devices --usb --no-wait
xtool dev run --usb
```

Una build alla volta. `xtool dev run --usb` firma e installa; aprire l'icona SN a mano.
`xtool launch` non funziona nell'ambiente verificato con iOS 17+ (debugserver RemoteXPC).
Non usare Xcode, simulatori o VM macOS, né reinstallare SDK/toolchain senza diagnosi.
Controllare firma/provisioning solo se necessario, senza copiare credenziali nei log.

## Server raggiungibile dall'iPhone

Nella sessione del 23 ottobre si usa **solo hotspot personale via USB**; non serve
che telefono e computer siano sul Wi-Fi dell’università. L’interfaccia USB del
computer è `enp8s0f3u1c4i2`, con indirizzo `172.20.10.3/28` osservato nella sessione.
`SNApiBaseURL` in `SN/Info.plist` punta a `http://172.20.10.3:3000`, con eccezione ATS
circoscritta. L’indirizzo può cambiare: verificarlo con `ip -br -4 address` prima
della prossima build. Non usare il vecchio `192.168.1.9` né ascoltare su `0.0.0.0`.

Dopo aver attivato Hotspot personale in modalità USB sul telefono:

```bash
npm exec next dev -- --hostname 172.20.10.3 --port 3000
```

Il server risponde solo sull’indirizzo USB. `localhost` nell’app indica il telefono.
Il test HTTP dal computer ha raggiunto `/api/bootstrap` e ottenuto 401 senza token;
non prova ancora la raggiungibilità dal telefono né un accesso MFA completo.
Il firewall bloccava i SYN dall’iPhone: confermato nei log kernel UFW con
`IN=enp8s0f3u1c4i2 SRC=172.20.10.1 DST=172.20.10.3 DPT=3000`. Aggiunta esclusivamente:

```bash
pkexec ufw allow in on enp8s0f3u1c4i2 proto tcp from 172.20.10.1 to 172.20.10.3 port 3000 comment 'SN sviluppo iPhone solo USB'
```

Per rimuoverla dopo lo sviluppo:

```bash
pkexec ufw delete allow in on enp8s0f3u1c4i2 proto tcp from 172.20.10.1 to 172.20.10.3 port 3000
```

La regola non apre la rete universitaria; le regole preesistenti restano invariate.
Dopo la correzione l’utente ha confermato accesso e feed sull’iPhone via USB.
Per rilascio serve HTTPS.

## Verifica M1 del 23 ottobre 2026

- `xtool dev build`: completata senza avvisi, target iOS 17, SDK Darwin esistente.
- `npm test -- tests/native-social.test.ts tests/native-auth.test.ts tests/security-api.test.ts`:
  29 test superati. Coprono bearer obbligatorio sulle scritture native, nessun
  fallback cookie, MFA, Origin web preservato, letture e limiti upload condivisi.
- `npm run typecheck` e lint mirato di route, social e test: superati.
- Esecuzione Swift dei modelli Foundation su Linux: 8 controlli superati, incluso
  `media_path: null` richiesto per i post testuali. Non è il runner `SNTests`.
- `xtool dev run --usb`: installazione e verifica al 100%, exit 0. Il primo tentativo
  aveva ricevuto provisioning Apple 409 (nessun device iOS corrispondente); il secondo
  è riuscito senza cambio account, registrazioni manuali o aggiornamento toolchain.
  La causa transitoria non è stata accertata. Aprire SN a mano sul telefono.
- Accesso, feed e foto nel profilo via USB confermati dall’utente il 23 ottobre, dopo
  la regola UFW. Log server: login 200, MFA 200, bootstrap 200 e media 200. Due tentativi
  MFA avevano ricevuto 503 prima del successo; nessun retry automatico è stato aggiunto.
- L’utente ha confermato anche il pulsante Nuovo post, pubblicazione riuscita e la
  nuova foto visibile nel post. Nei log osservati: native/post 200 e bootstrap 200;
  l’upload separato non è stato conservato come evidenza di questa prova manuale.
- Paginazione oltre la prima finestra, riapertura dopo pubblicazione, VoiceOver,
  Dynamic Type e aspetto chiaro restano da verificare. Aspetto scuro osservato su iPhone.
  Cattura reale USB del profilo in aspetto scuro acquisita; altre schermate e
  accessibilità non ancora verificate visivamente.

## Controlli del contratto M1 (Linux)

```bash
swiftc -module-cache-path /tmp/sn-swift-model-cache ios/SN/Models/Session.swift ios/SN/Models/Feed.swift ios/ContractChecks/main.swift -o /tmp/sn-ios-model-contract
/tmp/sn-ios-model-contract
```

Sono tredici controlli con dati sintetici dei modelli JSON, non test runtime SwiftUI
né il runner XCTest delle sessioni.

## Prove ripetibili

Dalla root:

```bash
swift test --package-path ios/ChatCrypto
ios/ChatCrypto/.build/debug/SNChatInterop > /tmp/sn-crypto-linux-report.json
node scripts/ios-crypto-interop.mjs verify /tmp/sn-crypto-linux-report.json
node scripts/ios-crypto-interop.mjs verify docs/evidence/ios-crypto-interop-2026-10-15.json
npm test -- tests/crypto.test.ts tests/native-auth.test.ts
```

Risultati registrati: due XCTest crypto Linux, 35 controlli interni, sei test Web Crypto;
rapporto `ios-cryptokit` del telefono verificato dal codice web. Procedura, estrazione
USB e rigenerazione vettori in [IOS-CRYPTO-INTEROP.md](../docs/IOS-CRYPTO-INTEROP.md).
Non rigenerare i vettori per continuare M1: cambierebbe il fixture ID del rapporto.

## Adapter M1 e prossimo passo

`GET /api/posts` e `GET /api/media` accettano ora identità bearer verificata come
bootstrap; senza Authorization il percorso web resta a cookie. Un header invalido
non ripiega mai sui cookie. `POST /api/native/post` e `/api/native/upload` richiedono
bearer e MFA e riusano mutazione social, RLS, quote, prenotazione byte e validazioni
del sito. Nessun bypass generale Origin: action/upload web restano protetti.
Nessuna migrazione o modifica cloud è stata eseguita per M1.

Aprire SN e completare il collaudo runtime sopra. M1 non è ancora dichiarata conclusa.
Per continuare con OpenCode: [OPENCODE.md](../docs/OPENCODE.md).

## Consolidamento sessione e feed — 23 ottobre 2026

Ripresa dal commit `3aeb037`: M1 già funzionante sul telefono, confermati dall’utente
app aperta, accesso e hotspot USB. Nessuna nuova tappa M2 dichiarata conclusa.

Correzioni ad AuthCoordinator:
- Logout: token, dati del feed e stato locale cancellati prima di attendere un rinnovo
  in corso. La revoca server attende ancora il token ruotato (F2/F4).
- Restore: un errore di rinnovo arrivato dopo logout viene ignorato tramite epoch;
  non può più ripristinare lo stato signedIn/offline. Caso riprodotto dal nuovo test
  prima della correzione, poi superato.

`bash scripts/check-ios-session.sh`: **11 XCTest superati** sul coordinatore reale,
modelli e protocolli. Copertura: single-flight, refresh rifiutato/offline, logout
concorrente e token revocato, ripristino, paginazione senza duplicati/fine finestra,
ripresa dopo errore e filtro follow/cerchie. Un test preesistente di logout chiamava
probe senza prima caricare i token: corretto affinché eserciti davvero il rinnovo.
I protocolli TokenStore/APIClient sono separati dalle implementazioni Apple/HTTP
per compilare la stessa logica senza dipendenze Apple. Lo shim Combine memorizza
soltanto valori: **non è verifica SwiftUI o Keychain**. Dettagli in
[SessionChecks](SessionChecks/README.md). Nessuna dipendenza di rete per questi test.

`xtool dev build` superato; `xtool dev run --usb` completato con installazione e
verifica al 100%, exit 0. L’avvio e il collaudo della nuova build non sono ancora
confermati dall’utente. Rete ricontrollata: Wi-Fi universitario disconnesso con
`nmcli device disconnect wlo1`; unica route predefinita via `172.20.10.1` sull’USB.
La rete Wi-Fi resta disconnessa a fine sessione. Backend sempre sull’indirizzo USB.
Paginazione sul telefono, riapertura dopo invio e accessibilità restano prove runtime
aperte finché non arriva una conferma esplicita; i test locali non le sostituiscono.

## Recupero connessione e immagini — 23 ottobre 2026

Conferma dell’utente dopo la riapertura: i post vengono caricati. Nessun pulsante
«Carica i post precedenti» con pochi post, quindi la paginazione oltre la prima
finestra resta non esercitata sul device. Segnalati caricamento foto molto lento e
avviso «No connection» persistente anche quando le immagini erano infine visibili.

Causa riprodotta con XCTest: `image()` completava senza aggiornare offline/errore.
Le foto erano inoltre scaricate di nuovo senza riuso tra feed e profilo. Correzioni:
- Una risposta media riuscita rimuove lo stato e l’avviso di connessione assente.
  Una foto già in cache non conta come prova di connessione ripristinata.
- In primo piano, durante offline, lettura bootstrap con attese 3, 6, 12, 24,
  poi 30 secondi tra i tentativi. Il task termina al recupero, al logout o quando
  l’app passa in background; nessuna scrittura ripetuta automaticamente.
- Le immagini fallite ripartono al recupero della connessione. Una singola richiesta
  per percorso condivisa fra letture contemporanee; cache NSCache solo in memoria,
  limiti richiesti 16 MiB e 24 elementi, svuotata al logout/sessione invalidata.
  Non esiste cache disco dei media. NSCache può espellere immagini prima dei limiti.
- La cancellazione URLSession non viene più tradotta in errore di connessione.

**16 XCTest locali superati**, inclusi i nuovi casi di avviso persistente, richieste
media duplicate, cache che non nasconde offline, pulizia al logout, recupero e
cancellazione. I primi due difetti sono stati riprodotti dai test prima del fix.
Build Darwin superata. Rimane da misurare il primo download sul telefono: la cache
riduce le richieste ripetute, ma non prova di aver risolto l’attesa iniziale della
rete/backend. Nessuna misurazione autenticata dei tempi media disponibile nei log
consultati; non attribuire la lentezza al provider senza evidenza.

Controllo rete locale: `/api/bootstrap` senza token ha risposto 401 in 51 ms dal
computer, vincolando curl all’interfaccia USB. Dimostra backend attivo e risposta
locale rapida, non misura Auth, download Storage o percorso dal telefono.

Installazione della correzione: primo tentativo `xtool dev run --usb` arrivato al
100% di trasferimento ma senza fase Verifying; interrotto con SIGINT dopo attesa,
non considerato riuscito anche se il processo è uscito 0. Secondo tentativo con
build finale anch’esso al 100% del trasferimento, verifica finale in attesa al
momento del salvataggio. Richiesto di tenere iPhone sbloccato sulla Home. Non
attribuire questo stato a un errore di firma senza diagnostica; non equivale a
runtime confermato. L’installer resta in attesa, aggiornare lo stato al suo esito.

Esito finale: dopo la richiesta di tenere il telefono sbloccato, il secondo
installer ha completato **Verifying 100%, exit 0**. La build con recupero automatico
e cache immagini è quindi installata e verificata via USB. La coincidenza con lo
sblocco non dimostra la causa dell’attesa. Aprire SN manualmente: velocità del primo
download e scomparsa automatica dell’avviso sulla nuova build attendono il collaudo
runtime dell’utente. Il push del fix e del grafo è riuscito (`e2e6492`) dopo due
HTTP 408 usando opzioni temporanee HTTP/1.1 e postBuffer; nessuna configurazione Git
persistente modificata e nessun ricorso al Wi-Fi universitario.


## Collaudo automatizzato M1 — 24 ottobre 2026, passaggio finale

Rapporto corrente: [IOS-M1-VERIFICA.md](../docs/IOS-M1-VERIFICA.md) (dal README iOS:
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
