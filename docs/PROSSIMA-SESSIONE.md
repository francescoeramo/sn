# Riprendere SN — istruzioni per sessioni e modelli futuri

## Rete sviluppo — 3 dicembre 2026

Ripristinato `sn-ios-dev` su `192.168.1.251:3000`; bootstrap non autenticato
verificato con risposta 401. Servizio transitorio: al prossimo «Connessione
assente» verificare l’unità e l’IP corrente prima di cambiare endpoint.

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3 è implementata. Restano i collaudi con account reali. [Stato e verifiche](STATO-IOS.md)
<!-- sn-ios-context:end -->

## Ripresa M2 e M3 — 3 dicembre 2026

- M2.1–M2.4 sono implementate. Per l’accettazione M2 eseguire la matrice
  viewer con account di prova autorizzati. Le prove locali già passate possono
  essere consultate nella [matrice M2](IOS-M2-VERIFICA.md).
- M3.1–M3.4 sono implementate. Riprendere dal collaudo con account di prova
  autorizzati, dal picker album reale e da VoiceOver. Per le prove sintetiche
  seguire il [verbale M3](evidence/ios-m3-chiusura-2026-12-03.md).
- Per il prossimo sviluppo seguire il [percorso di rilascio](PERCORSO-APP-STORE.md).
  La conversazione cifrata di gruppo appartiene a M4.3.
- Le istruzioni datate qui sotto sono checkpoint storici. Seguire
  [GEMINI.md](../GEMINI.md) e [ANTIGRAVITY.md](ANTIGRAVITY.md) per Antigravity.

## Ripresa dopo la gestione della chat diretta — 2 dicembre 2026

La chat nativa è in grado di inviare foto cifrate, impostare la durata,
eliminare messaggi, mostrare gli orari e recuperare un invio ambiguo.
Il prossimo incremento può collegare le buste cifrate di gruppo.
[Stato e verifiche](STATO-IOS.md).

## Checkpoint precedenti

### Ripresa dopo ricevute e immagini — 2 dicembre 2026

La chat nativa mostra gli stati, invia ricevute solo per i messaggi
decifrati visibili e apre immagini cifrate su richiesta. Il prossimo
incremento può aggiungere invio immagini o buste cifrate di gruppo.
Restano le prove Supabase con due account reali. [Stato](STATO-IOS.md).

## Ripresa dopo la chat diretta — 2 dicembre 2026

Il testo sincronizzato tra contatti reciproci viene letto e inviato con
E2EE M0.5. Le prove locali e i dieci controlli iPhone sono in
[STATO-IOS.md](STATO-IOS.md). Il prossimo incremento può applicare le
ricevute a una revisione visibile, poi collegare allegati e chat cifrata
di gruppo. Il collaudo con due account Supabase resta da eseguire.

## Ripresa dopo la registrazione chat — 2 dicembre 2026

Lo [stato iOS](STATO-IOS.md) contiene i checkpoint di Feed a icone, foto
profilo, carosello, Cerchie, Gruppi chat e identità del dispositivo.
Proseguire con una conversazione diretta cifrata usando la chiave locale e
il contratto M0.5, poi estendere ai gruppi. Restano i collaudi reali
multi-account e il selettore foto profilo, verificato con una fixture
per la resa in app. Le sezioni sotto sono storiche.

## Ripresa dopo inviti e contributi agli album — 2 dicembre 2026

Il checkpoint corrente è in [STATO-IOS.md](STATO-IOS.md). Su iPhone sono
verificati con fixture commenti, salvati, reazioni, sondaggi, ricerca,
lettura e chiusura degli album, contributi fotografici, risposte agli
inviti e revoca del permesso foto. La migrazione additiva è presente in
`sndb`. Restano il collaudo cloud con più account e l’uso del picker reale
nel nuovo compositore album. Il Feed iOS ha una prima direzione grafica
carta e terracotta, verificata in chiaro e scuro.

I checkpoint seguenti sono storici.

## Ripresa dopo la pubblicazione avanzata — 26 novembre 2026

Verifiche automatiche principali e build passate. Le evidenze UI residue a testo
massimo sono aperte: non ripetere suite a ciclo senza una nuova richiesta del
proprietario; dettagli nel verbale della pubblicazione avanzata.

Carousel, sondaggi e apertura collaborazioni/inviti implementati. Prima di
modificare il codice leggere il [verbale corrente](evidence/ios-advanced-publishing-2026-11-26.md),
poi scegliere una fetta completa M3.2 dettaglio post/commenti/reazioni/salvati.
Non ripartire dai vecchi gate del form profilo o dalle relazioni già implementate.
Restano gestione globale dei blocchi, ciclo album/voto nativi e collaudi cloud
multi-account. M2 player e VoiceOver precedenti restano confermati.

Non ritentare la pubblicazione dopo esito incerto: post/media/inviti non sono
un'unica transazione e il server segnala 500 dopo una scrittura parziale.
Rileggere prima i contenuti; nessun retry automatico delle scritture.
Per Antigravity usare GEMINI.md e docs/ANTIGRAVITY.md aggiornati.
I verbali successivi in questo file sono storici e non assegnano il prossimo incarico.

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


## Ripresa M2.3/M2.4 — 21 novembre 2026

Video e visualizzazioni private implementati e installati via USB con Verifying
100%. Prove automatiche concluse: 82 test Swift Linux, 213 server/regole,
build Darwin/web; su iPhone 50 controlli interni, 80 UI video, 28 fuori schermo,
28 foto scuro, 28 foto chiaro e 56 composer foto. App normale e preferenze
ripristinate. Le fixture usano soltanto contenuti sintetici .invalid.

Resta il collaudo del proprietario: picker/pubblicazione/player video reali,
audio/pausa/ritorno dal background e ascolto VoiceOver. La richiesta è stata
inviata; non usare altre fixture mentre il proprietario prova l'app. Per la
matrice viewer cloud servono account di prova autorizzati. Non sostituire queste
prove con quelle embedded. Stato in [STATO-IOS.md](STATO-IOS.md), matrice in
[IOS-M2-VERIFICA.md](IOS-M2-VERIFICA.md) ed evidenze JSON collegate.
Non ripetere la diagnosi metadati risolta, né tappe concluse senza regressione.
Nessuna nuova migrazione, accesso a file privati o pubblicazione automatica.
Quota residua non osservabile. M2.2 foto resta confermata dal proprietario.

## Ripresa M2.2 — 21 novembre 2026

M2.2 implementata e installata via USB, Verifying 100%. Il proprietario ha
ripristinato il login Apple con la copia ufficiale xtool 1.24.0 in
`/tmp/sn-xtool124/squashfs-root/AppRun`. 32 controlli interni e 56 controlli
finali del composer su iPhone superati. Tema, testo e avvio normale ripristinati.
Corretta la chiusura del composer al cambio Dynamic Type; sheet ora nel Feed.

**Prossimo passo: M2.3 — video**, secondo PIANO-IOS-M2.md. Il proprietario ha
ripristinato Supabase, sospeso per inattività, e conferma pubblicazione della
storia foto e visione nel player. M2.2 chiusa per lo sviluppo successivo.
Il precedente 503 auth_unavailable non richiede una modifica al client.
La conferma non costituisce ascolto VoiceOver o prova integrale della matrice.
Non ripetere M1/M2.1/M2.2 senza una regressione concreta.
Dettagli e prove in [STATO-IOS.md](STATO-IOS.md) e [README iOS](../ios/README.md).
Non leggere configurazioni o credenziali.


## Checkpoint strumenti e memoria — 14 novembre 2026

Riferimento iniziale Git: `526958e` (runtime Node 26). Nessuna feature iOS nuova
in questa sessione: **il prossimo incremento resta M2.2, pubblicazione storie
foto**, secondo [PIANO-IOS-M2.md](PIANO-IOS-M2.md). M1/M2.1 non vanno rifatte.
Le ottimizzazioni web successive al 27 ottobre non riaprono queste tappe.

Per OpenCode 2.2.5: [OPENCODE.md](OPENCODE.md), comando `/sn-resume`, skill
`app-development` e `sn-ios-xtool`. Il piano completo, con criteri di uscita
per parità nativa, backend HTTPS, firma/distribuzione, TestFlight, App Review,
pubblicazione e manutenzione è [PERCORSO-APP-STORE.md](PERCORSO-APP-STORE.md).
La guida e il prompt SN sono allineati; il profilo locale potenzialmente
contenente credenziali non è stato letto o sovrascritto.

Non leggere/analizzare/modificare/versionare .env, chiavi, token privati,
credenziali, firme o config provider/auth, anche se vecchi documenti indicano
di farlo. Non aprire `creaInvito.txt`. Usare esclusioni e file consentiti espliciti.
Il divieto comprende i diff/staging. Nessun deploy, cloud, nuova spesa o invio
Apple effettuato. Nessuna quota residua d'abbonamento osservabile: al 10% si
salva e si ferma solo se il servizio rende disponibile quel valore.

Lavoro preesistente da preservare: modifiche/output Graphify, directory locali
.codex/.gemini e cache Python. Non includerli nel commit della documentazione.
Questa sessione non richiede un rebuild Graphify perché cambia soltanto
documentazione, comandi Markdown e il template di configurazione degli agenti.

Il blocco seguente e i rapporti datati conservano le prove storiche dell'app.

Passaggio realmente ricevuto da OpenCode nella sessione
`ses_e28506f9dffe3pXzxUmHPoe8i2` («SN: workflow e checkpoint 14 novembre 2026»):
sn_quick ha confermato il checkpoint usando solo gli allegati, senza tool o
modifiche. Prove strumenti in `docs/evidence/opencode-tooling-2026-11-14.json`.

Aggiornamento del 27 ottobre 2026. Istruzioni indipendenti dal modello/provider.
M1 accettata per la tappa di sviluppo: picker/VoiceOver confermati dall’utente,
colore del titolo Profilo corretto, Dynamic Type massimo realmente applicato e
verificato su iPhone. Rilievi strumentali residui motivati nel rapporto finale.
Non implica audit certificato, parità completa o rilascio. Vault non sincronizzato.

## Accettazione del proprietario — 27 ottobre 2026, fine sessione

Il proprietario ha chiesto: «consideralo funzionante, aggiorna i file .md, i push e fermati».
M2.1 è quindi accettata come funzionante per proseguire lo sviluppo. Questa è
un’accettazione esplicita del proprietario: non attesta un nuovo ascolto VoiceOver,
un nuovo audit o una nuova esecuzione dei test. Il rapporto tecnico conserva i
limiti originali. Sessione fermata dopo aggiornamento documentale e push.
Prossimo incremento alla ripresa: **M2.2 — pubblicazione storie foto**.

## Lettura iniziale

1. `AGENTS.md` e **tutto** `docs/MANUALE-PROGETTO.md`, come richiesto dal repository.
2. [STATO-IOS.md](STATO-IOS.md): riepilogo autorevole di stato e gate aperti.
3. [README iOS](../ios/README.md): comandi, ambiente e rapporti verificati.
4. [Piano nativo](PIANO-APP-NATIVA.md) per invarianti;
   [piano M2](PIANO-IOS-M2.md) soltanto per lo sviluppo della nuova tappa.
5. `git status --short` e diff dei file coinvolti; preservare lavoro preesistente,
   lockfile, evidenze e `creaInvito.txt`. Non copiare segreti in output/documenti.

Non partire da un vecchio prompt “inizia M1” o “solo auth/bootstrap sono bearer”.
M1 è già implementata e installata, inclusi bootstrap dedicato, profilo paginato,
avvisi, gestione Keychain e concorrenza. M0.5 è chiusa: non rigenerare i vettori.

## Primo lavoro ancora necessario

Seguire la sezione «Ripresa M2 e M3» in apertura. Le API native e il bootstrap
M1 sono già implementati. Le prove locali M2 e la conferma del proprietario
restano valide. Il collaudo Supabase dei viewer richiede account distinti.

## Vincoli da conservare

- SwiftUI, SwiftPM e xtool su Linux; una build alla volta da `ios/` con
  `xtool dev build`. Non reinstallare toolchain o proporre simulatori iOS Linux.
- API server-mediated: bearer verificato, MFA, RLS e no-store; Origin per il web,
  allowlist nativa esplicita, nessun client amministrativo per operazioni utente.
- Refresh single-flight e epoch; token Keychain e recupero dei fallimenti di
  salvataggio; logout immediato e revoca best effort; HTTP effimero, media RAM.
- Nessun retry automatico delle scritture con esito ambiguo; preservare protezioni
  delle foto selezionate e letture concorrenti alla pubblicazione.
- Nessuna modifica cloud, spesa, deploy o attivazione federata implicita.
- Verificare rete/servizio prima di cambiare configurazione: l'ultimo indirizzo USB
  documentato non è un valore fisso. Non spostare automaticamente backend su Wi-Fi.
- Le API Next cambiano: prima di codice Next leggere la guida installata pertinente.
- Usare Graphify per domande sul codice; dopo modifiche al codice eseguire
  `graphify update .`. Una sessione solo Markdown non richiede rebuild AST.

## Comandi e significato delle prove

Dalla root: `python scripts/check-ios-m1.py` esegue il percorso locale; usare
Python/venv specificati nel README per i flag device. `bash scripts/check-ios-session.sh`
usa codice reale con shim Combine: non è il runner Darwin/SwiftUI. I due test crypto
Linux sono una suite separata. Build, installazione e runtime sono tre esiti distinti.
Per i dettagli correnti usare i parser dei comandi e il README, senza inventare flag.

Questa è una guida alla ripresa, non un comando per ripetere tutti i test a ogni
sessione: scegliere verifiche pertinenti al diff. Per una modifica solo documentale,
controllare link, coerenza e `git diff --check`; non attestare nuovi test dell'app.

## Chiusura di ogni sessione

Aggiornare `STATO-IOS.md` quando cambia lo stato e il README operativo quando
cambiano comandi/ambiente. Conservare verbali datati senza riscriverne gli esiti.
Riportare: obiettivo, file cambiati, comandi e risultati realmente eseguiti,
build/installazione/runtime, limiti, prossimo singolo incremento e ripristino device.
Non creare rapporti “passed” per prove pianificate o assimilare test stub a RLS cloud.

## Vault Obsidian

Il vault locale è `/home/fra/Documents/SN Graphify`. L'utente ha chiesto di rimuovere
l'esportazione enorme di Graphify: **non ricreare note per simbolo o `graph.canvas`**.
Il grafo originale del repository è separato e va conservato.

Nel vault tenere guide collegate per argomento e fonti complete in sottocartelle.
Il filtro `tag:#sn/mappa` mostra solo le guide principali; evitare di assegnarlo a
migrazioni, evidenze e ogni copia del sorgente. Sincronizzare le fonti modificate,
aggiornare i checksum nel manifesto e verificare i wikilink senza sovrascrivere
note personali. Il vault è una copia locale, non una sincronizzazione automatica.

## Prompt breve pronto da usare

```text
Riprendi SN iOS. Leggi AGENTS.md, docs/MANUALE-PROGETTO.md,
docs/STATO-IOS.md, ios/README.md e docs/PROSSIMA-SESSIONE.md; controlla il diff.
Profili/relazioni e pubblicazione avanzata implementati. Leggi anche
docs/evidence/ios-advanced-publishing-2026-11-26.md per contratto e prove.
M2 player confermato; viewer cloud multi-account aperti. Segui STATO-IOS.md,
un incremento alla volta, preservando web/RLS/sessione.
Distingui pianificato, implementato, testato, installato e verificato su iPhone.
```
