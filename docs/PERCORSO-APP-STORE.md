# SN — percorso dal checkpoint all'App Store e alla manutenzione

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 26 novembre 2026:** profili e relazioni implementati;
> compositore avanzato con carousel, sondaggi e apertura collaborazioni/inviti.
> [Stato e prossimo passo](STATO-IOS.md) · [Contratto e prove della pubblicazione](evidence/ios-advanced-publishing-2026-11-26.md).
> M2 player e VoiceOver precedenti confermati; prove cloud multi-account aperte.
> I verbali datati precedenti restano storici; prevale lo stato corrente.
<!-- sn-ios-context:end -->

## Checkpoint corrente — 26 novembre 2026

Stato e priorità in [STATO-IOS.md](STATO-IOS.md); pubblicazione avanzata nel
[verbale dedicato](evidence/ios-advanced-publishing-2026-11-26.md). Le sezioni datate precedenti sono storiche.

## Stato al 21 novembre 2026

Foto e video M2 implementati, installati e confermati funzionanti dal proprietario.
Viewer privati implementati. Restano i gate specifici VoiceOver, background e
matrice cloud multi-account: [stato](STATO-IOS.md), [verifica](IOS-M2-VERIFICA.md).
Il caricamento video è stato confermato dopo la correzione dell'estensione `.source`.
Limite video corrente 20 MB / 20 s, sorgente iOS 64 MiB; migrazione del limite già
applicata a `sndb` con autorizzazione. I contratti di seguito vanno letti con
questo aggiornamento; le sezioni datate precedenti restano verbali storici.


Piano operativo del **14 novembre 2026**. Documento di lavoro per Codex e
OpenCode; non è una dichiarazione di completamento, una scadenza o una
pubblicazione autorizzata. Stato autorevole del client: [STATO-IOS.md](STATO-IOS.md).
Primo incarico alla ripresa: **gate manuali residui M2**, secondo lo stato corrente.

## 1. Punto raggiunto e prove disponibili

| Area | Stato documentato | Prova o limite |
| --- | --- | --- |
| M0, sessione nativa | Funzionante su iPhone | Conferme del proprietario e rapporti storici; non ripetere da zero |
| M0.5, interoperabilità crypto | Completata | CryptoKit iPhone e verifica web; non rigenerare vettori senza regressione |
| M1, feed/profilo/post foto | Chiusa per lo sviluppo | Bootstrap nativo ristretto, archivio proprio, composer, concorrenza, avvisi, Keychain |
| M2.1, storie foto in lettura | Implementata, installata, accettata il 27 ottobre | 68 XCTest Linux e 56 controlli sintetici iPhone nel rapporto storico; ascolto VoiceOver del player non attestato |
| M2.2 / M2.3 / M2.4 | Implementate e installate | Foto/video confermati dal proprietario; viewer cloud multi-account e accessibilità specifica da verificare |
| Web | Ottimizzazioni successive a M2.1 | Bootstrap Home ridotto, risposte rapide ai salvati e runtime Node 26 nei commit fino a 526958e |
| Backend cloud | Progetto dedicato già usato, controlli parziali documentati | Nessuna nuova verifica cloud in questa sessione; non ricreare progetto o migrazioni già applicate |
| Distribuzione | Nessuna evidenza di TestFlight o App Store nei documenti esaminati | Firma di sviluppo e installazione xtool non sono distribuzione App Store |

I numeri dei test sopra appartengono alle esecuzioni datate, non a nuove prove
del 14 novembre. Questa sessione aggiorna strumenti, workflow e memoria;
non implementa M2.2 e non esegue nuovi test applicativi SN.

## 2. Regole per tutto il percorso

1. Conservare SwiftUI/SwiftPM/xtool su Linux per lo sviluppo e il target iOS
   corrente finché il codice non richiede una scelta diversa. Niente migrazione
   preventiva a React Native o cambio backend. Un solo incremento e una build
   Darwin alla volta.
2. Riusare dominio server e API mirate: bearer verificato, MFA, RLS, no-store;
   Origin e cookie del web invariati. Nessun allargamento globale di /api/action
   e nessun caricamento dei futuri domini nel bootstrap M1.
3. Preservare refresh single-flight, epoch, Keychain, logout immediato,
   sessione offline conservata, HTTP effimero e cache media RAM. Nessun retry
   automatico delle scritture con esito ambiguo.
4. Non aprire, analizzare, copiare, modificare, committare o inviare .env,
   esempi .env, credenziali, chiavi private, token, certificati o config provider.
   Nessun dump ambientale. Le attività che richiedono tali materiali restano
   dipendenze di una futura sessione autorizzata con un canale sicuro.
5. Automazione su fixture interne sintetiche, nessuna navigazione AX della
   galleria o superfici personali. Agent-desktop opera il desktop del computer:
   non è un driver iPhone. VoiceOver ascoltato e picker reale restano prove
   distinte da snapshot, build e test Linux.
6. Documentare ogni gate come non iniziato, in corso, superato o bloccato, con
   revisione, comando, ambiente e prova. Nessuna percentuale inventata di parità.
   Proseguire autonomamente nel lavoro autorizzato, senza usare il piano come
   consenso a spese, deploy, inviti, operazioni cloud o pubblicazione.

## 3. M2.2 — contratto implementato, storico del percorso

**Ingresso:** leggere [piano M2](PIANO-IOS-M2.md), stato, runner e contratto M1.
Usare Graphify per localizzare solo route, validazioni, upload, composer e test
necessari; non rigenerare il grafo a partire da file privati.

1. Confermare il contratto proposto POST /api/native/story con test prima
   dell'UI. Imporre kind=story sul server; derivare identità, proprietà media,
   scadenza e quota dal dominio esistente. Non introdurre migrazioni per default.
2. Coprire bearer assente/invalido con cookie presente, MFA insufficiente,
   corpo malformato, foto altrui, limite byte, blocchi e scadenza server.
   Conservare i test Origin del sito e quelli di native/post.
3. Aggiungere composer SwiftUI: foto obbligatoria, descrizione entro 128 e
   avviso entro 160 secondo le semantiche Unicode già concordate col server;
   anteprima, alt dove previsto, rimozione/sostituzione e conferma scarto.
4. Riusare preparazione JPEG M1 fuori UI, cancellazione e revisioni selezione;
   non inoltrare metadati originali. Applicare i limiti esistenti senza
   introdurre upload video in questo incremento.
5. Separare preparazione/upload/pubblicazione. Conservare il percorso upload
   quando è recuperabile dopo una validazione fallita. Un timeout o una
   risposta persa richiedono controllo dell'elenco prima di ripubblicare.
6. Dopo successo aggiornare le storie senza che letture precedenti cancellino
   il nuovo elemento. Logout/cambio account invalidano task, bozza e risposte.
7. Eseguire test server mirati, XCTest Linux/contratti pertinenti e build
   xtool. Preparare fixture DEBUG riconoscibili per loading, errore e successo.
8. Installazione con Verifying confermato; collaudo del flusso completo solo
   nell'ambiente/account di test autorizzato. Non inserire storie in account
   reali per produrre automaticamente una prova.

**Uscita:** criteri M2.2 verificati per i livelli disponibili, regressioni M1
preservate e memoria aggiornata. Se manca il runtime, registrare precisamente
il gate aperto senza dichiarare chiuso l'intero incremento.

## 4. M2.3 e M2.4 — implementate, completare i gate

### M2.3 — video

Definire MIME/contenitore/codec accettati e una prova del trasporto privato verso
AVPlayer sul target corrente. Massimo 20 secondi e 20 MB nel client; documentare
che il controllo byte del backend non certifica da solo la durata del video.
Preparazione e conversione cancellabili fuori UI, limiti sorgente, errori
comprensibili e cancellazione dei temporanei privati. Nessun URL pubblico o
bearer nella query. Provare play/pausa/audio, background, chiusura, scadenza e
logout. Avanzamento a fine filmato o limite previsto, senza consumare tempo
in pausa. Uscita con fixture video sintetiche su device e regressioni foto.

### M2.4 — visualizzazioni e viewer privati

Finalizzare POST view e GET viewers proposti nel piano. Derivare il viewer
dall'identità verificata; ricevuta solo dopo media visibile con consenso e app
in primo piano. Duplicati innocui, nessun retry cieco. Elenco viewer riservato
all'autore, paginato e protetto da RLS. Provare estranei, blocchi, revoca,
scadenza e cancellazione. Riordino visto/non visto dopo chiusura del player,
senza classifiche o contatori pubblici. Uscita: matrice M1+M2, VoiceOver del
player realmente ascoltato, Dynamic Type e chiaro/scuro documentati.

## 5. Parità successiva: ordine proposto, da dettagliare un incremento alla volta

Le sigle M3+ sotto sono **organizzazione proposta**. Le implementazioni correnti
sono indicate nello stato autorevole e nei verbali del 26 novembre. Confrontare sempre PRODUCT.md, roadmap e sito effettivo.
Ogni blocco richiede API ristrette, UI, demo pertinente, autorizzazioni,
export/cancellazione, test, accessibilità e documento di chiusura.

| Ordine | Flusso da completare | Prove e dipendenze di uscita |
| --- | --- | --- |
| M3.1 | Profilo altrui, modifica profilo e relazioni/follow | Visibilità pubblica/privata, richieste, blocco/sblocco, revoca immediata e pagine finite |
| M3.2 | Dettaglio post, commenti, reazioni, salvati e ricerca | Contratti coerenti al web, nessun contatore pubblico vietato, paginazione, errori e risultati vuoti |
| M3.3 | Pubblicazione carousel/sondaggi e apertura collaborazioni/inviti implementate; ciclo album e voto nativo aperti | [Contratto e prove](evidence/ios-advanced-publishing-2026-11-26.md); quote e RLS esistenti preservate, cloud multi-account da verificare |
| M3.4 | Notifiche e preferenze di espressività | Menzioni/risposte/condivisioni autorizzate, stato letto privato; nessun consenso push implicito |
| M4.1 | Chat 1:1: dispositivo e custodia chiavi | Persistenza locale protetta, ciclo vita chiavi e interoperabilità M0.5 preservata; perdita dispositivo spiegata |
| M4.2 | Chat 1:1: UI, testo, allegati, ricevute e scadenze | Due account/dispositivi sintetici autorizzati, messaggi alterati, offline, cancellazione e logout; nessuna promessa Signal/forward secrecy |
| M4.3 | Gruppi cifrati | Membership, revisioni chiavi, rimozioni, più dispositivi, concorrenza e revoca; nessuna riscrittura protocollo implicita |
| M5.1 | Cerchie e relativi post | Inviti/ruoli, immagini, rimozione, contenuti multi-cerchia, autorizzazioni server e cleanup |
| M5.2 | Eventi e album condivisi | Organizzatore/partecipante/estraneo, inizio evento, contributi revocati, quote e cancellazione |
| M5.3 | Digest, scoperta intenzionale e preferenze | Opt-in separati e disattivati inizialmente, motivi spiegabili, nessun ranking/feed infinito; provider email non presunto disponibile |
| M6.1 | Registrazione su invito, conferma email e recupero password | Rate limit, invito scaduto/usato, link scaduti/riaperti, ritorno all'app e recovery PKCE progettato e provato |
| M6.2 | Account e sicurezza | Gestione MFA/sessioni, export, cancellazione account avviabile dall'app e pulizia completa; conferme chiare e recupero degli errori |
| M6.3 | Moderazione utilizzabile dal client | Segnalazione, blocco, rimozione, ban temporaneo/permanente, audit riservato, contatto assistenza e procedura ricorso |
| M6.4 | Parità trasversale | IT/EN, chiaro/scuro, Dynamic Type, VoiceOver, rete lenta/offline, ritorno in foreground e link profondi |

Per ogni riga compilare una matrice `funzione web → stato iOS → API → test →
runtime → residuo`. Il perimetro della prima release può essere ridotto solo
con una scelta di prodotto esplicita; non chiamare una beta parità completa.
Federazione e dirette restano filoni separati: worker federato spento finché
non collaudato, nessun servizio live aggiunto per completare il client.

## 6. Backend raggiungibile e affidabile prima della beta distribuita

1. Confermare il progetto SN dedicato e l'effettivo stato delle migrazioni senza
   ricreare gli ambienti. Confrontare le evidenze esistenti prima di nuovi test.
2. Preparare hosting compatibile con Node 26 e il lockfile corrente, dominio
   HTTPS stabile, callback e API native. Non trasferire IP LAN/hotspot e
   deroghe ATS di sviluppo nella build Release. Nessun segreto nell'app.
3. Configurare in una futura attività autorizzata i servizi tramite i rispettivi
   canali protetti, rispettando il divieto corrente di accesso ai file segreti.
   Testare SMTP, inviti, conferma e recupero con account dedicati; una modifica
   di template nel repository non configura automaticamente il provider.
4. Completare [VERIFICA.md](VERIFICA.md) e [CHECKLIST-DEPLOY.md](CHECKLIST-DEPLOY.md):
   Auth/MFA, RLS diretta, privacy follow/blocchi, Storage privato, quote reali,
   concorrenza multi-connessione, export, cancellazione e header/CSP in hosting.
   I test embedded/stub non sostituiscono questi servizi.
5. Pianificare cleanup e backup DB+Storage cifrato, provarne ripristino in un
   ambiente separato e annotare tempi, limiti e responsabilità. Il workflow
   maintenance esistente è manuale; non affermare che uno schedule sia attivo.
6. Definire monitoraggio senza payload personali: errori, latenza, fallimenti
   cleanup/backup, spazio, traffico, email e costi. Soglie iniziali da scegliere
   sulla misura reale, con limiti di spesa e nessun upgrade automatico.

**Uscita:** backend HTTPS collaudato dal client, restore provato, manutenzione
osservabile, responsabilità e recupero documentati. Il piano non esegue il deploy.

## 7. Build di distribuzione: gate distinto dallo sviluppo Linux

La build xtool installata con provisioning di sviluppo non dimostra un archivio
caricabile in App Store Connect. Prima di organizzare TestFlight:

1. Verificare iscrizione Apple Developer, ruoli App Store Connect, identità
   giuridica/contratti, disponibilità del bundle ID definitivo e scheda app.
   Non iscrivere account o accettare contratti a pagamento in questa sessione.
2. Fare una prova di fattibilità dell'archiviazione/distribuzione con gli
   strumenti ufficialmente supportati al momento. Mantenere lo sviluppo su
   Linux; se xtool non copre l'invio, predisporre un percorso macOS/Xcode
   dedicato al rilascio senza sostituire il workflow Linux o improvvisare VM
   macOS. Il percorso di distribuzione non risulta ancora verificato.
3. Verificare il minimo SDK richiesto sulle pagine Apple al momento della
   submission: non fissare una versione ricavata da vecchi appunti. Compatibilità
   del deployment target e minimo SDK di compilazione sono vincoli diversi.
4. Preparare configurazione Release, numero versione/build crescente, icona,
   entitlements strettamente necessari, localizzazioni e usage description.
   Niente fixture DEBUG, endpoint LAN, menu diagnostici o log di autenticazione.
5. Inventariare SDK e API soggette a dichiarazioni privacy; verificare manifest,
   required-reason API, simboli e crash report della build effettiva.
6. Gestire certificati/profili e materiali di firma esclusivamente nel canale
   sicuro autorizzato. Nessun file di firma o credenziale nel repository.
7. Produrre e validare l'artefatto, conservare revisione e simboli in archivio
   privato; distinguere archivio generato, upload riuscito e processing Apple.

**Uscita:** un artefatto di distribuzione accettato dal processing Apple con
provenienza e configurazione riproducibili, prima di dichiarare pronto TestFlight.

## 8. Privacy, contenuti utenti e materiali App Store

Questa è una lista di lavoro, non un'attestazione legale. Verificare le regole
Apple aggiornate e la documentazione effettiva prima dell'invio.

- App con contenuti utenti: filtraggio appropriato, segnalazione, blocco,
  gestione tempestiva delle segnalazioni e contatto pubblicato; collaudare che
  siano raggiungibili anche dal client. Non rimandare tutto al pannello web.
- Cancellazione account avviabile dall'app e rimozione dei dati associati secondo
  le regole applicabili; provare gli errori Storage e le riprese del cleanup.
  Sospendere o disattivare l'account non equivale a cancellarlo.
- Informativa pubblica accessibile in app e nella scheda; dati dichiarati in
  App Privacy coerenti con app, backend e SDK, incluse chat e media. Dichiarare
  correttamente metadati e limiti E2EE; nessun analytics personale aggiunto per default.
- Verificare classificazione per età e categorie UGC, impostazioni territori,
  eventuale status del distributore UE e i dati richiesti da App Store Connect.
- Valutare gli obblighi di export compliance per la crittografia realmente
  presente. Non impostare esenzioni senza verificarne l'applicabilità.
- Se si introducono login social, ricontrollare i requisiti Sign in with Apple;
  l'accesso email attuale non autorizza l'aggiunta di un provider o flusso diverso.
- Preparare nome, sottotitolo, descrizione IT/EN, parole chiave, URL supporto e
  privacy, screenshot dei dispositivi richiesti con soli contenuti sintetici,
  eventuale anteprima, copyright e release note aderenti alle funzioni reali.
- Preparare note per App Review: beta su invito, percorso funzionale,
  moderazione, MFA e backend disponibile. Credenziali dell'account di revisione
  vanno nel canale privato Apple, mai nei Markdown o screenshot versionati.

**Uscita:** scheda completa e coerente con la build, account review funzionante,
checklist privacy/UGC verificata e limiti comunicati senza dichiarazioni assolute.

## 9. TestFlight, revisione e pubblicazione

1. Distribuzione interna: installazione da TestFlight, primo avvio, aggiornamento
   dalla build precedente, login/MFA e tutte le operazioni critiche su backend
   HTTPS; nessun requisito di server locale o collegamento USB.
2. Beta esterna solo dopo i passaggi Apple richiesti. Invitare tester autorizzati
   nel limite di prodotto: i 20 account SN e i limiti TestFlight sono distinti.
   Nessun invito automatico a contatti personali.
3. Raccogliere crash, feedback e prestazioni senza messaggi/media/token. Provare
   versioni iOS supportate e dispositivi disponibili, rete lenta, sessioni scadute,
   blocchi, quote, cancellazioni, accessibility e recupero dopo background.
4. Correggere i difetti, incrementare build e ripetere soltanto i gate pertinenti;
   congelare release candidate e annotare differenze dai test precedenti.
5. Con RC e materiali pronti, eseguire il controllo finale di revisione e inviare
   la versione tramite App Store Connect nell'attività di rilascio autorizzata.
   Un upload completato non equivale ad approvazione o disponibilità pubblica.
6. Seguire richieste/rejection con risposte concrete e nuova evidenza; nessun
   bypass nascosto per review o server differente che mascheri le funzioni.
7. Dopo approvazione, rilasciare secondo la strategia scelta e verificare la
   disponibilità reale della scheda, installazione e flusso su build pubblica.
   Se il rilascio graduale è disponibile per quel tipo di versione, valutarlo;
   non presumere che copra automaticamente la prima pubblicazione.

**Uscita:** versione effettivamente disponibile nei territori previsti, smoke
test riuscito, backend monitorato e runbook pronto. Non esiste una data garantita.

## 10. Manutenzione e aggiornamenti dopo il rilascio

| Frequenza proposta | Attività | Evidenza e risposta |
| --- | --- | --- |
| Dopo ogni release e nelle prime 24–72 ore | Crash, errori API, login/MFA, media, cleanup, code e recensioni/supporto | Confrontare con la baseline, aprire difetti con build e passi sintetici; nessun payload privato |
| Quotidiana automatizzata | Cleanup storie/orfani/account, esito backup, servizio HTTPS e budget/quote | Heartbeat e allarme sul fallimento; documentare retry idempotente e recupero del job |
| Settimanale | Segnalazioni UGC, ticket, errori ricorrenti, dipendenze vulnerabili e consumi | Triage con priorità, assegnazione e scadenza; evitare backlog senza responsabile |
| Mensile | Dipendenze/toolchain, regressioni, backup retention, uso storage e prestazioni | Aggiornamenti piccoli con compatibilità vecchi client, test e release note |
| Almeno trimestrale | Restore completo DB+Storage in ambiente separato e revisione accessi | Rapporto con tempi reali e difetti; una copia non provata non chiude il gate |
| Prima di ogni scadenza piattaforma | Requisiti Apple/SDK, certificati, contratti, classificazioni e privacy | Agenda delle scadenze e build di prova; niente attese fino al blocco della submission |
| A ogni cambio funzionale | App Privacy, permessi, informativa, moderazione ed export compliance | Verifica aderente alla nuova build; aggiorna scheda e note solo dove cambia il comportamento |

### Procedura di aggiornamento ordinario

Riprodurre il problema o definire la feature; scegliere incremento con test;
preservare client App Store già installati; migrazioni additive con letture
compatibili; CI e build; TestFlight per i flussi modificati; nuova build e
release note; review Apple quando richiesta; smoke test dopo disponibilità.
Le nuove funzioni restano soggette ai vincoli di prodotto: nessuna monetizzazione
ads, ranking opaco o nuova raccolta dati introdotti come manutenzione.

### Hotfix, rollback e incidente

Classificare impatto e limitare la funzione interessata con controlli server
già previsti, preservando accesso e cancellazione. Non affidarsi al rollback
immediato di un'app già installata: mantenere backend compatibile e preparare
una build correttiva. Un rollback backend richiede prova di compatibilità dati;
non annullare migrazioni distruttive alla cieca. Conservare timeline e sole
evidenze necessarie, informare gli utenti attraverso il canale autorizzato,
verificare recupero e correggere la causa. Gestione di credenziali/rotazioni
richiede la sessione sicura dedicata: il divieto corrente rimane valido.

## 11. Checkpoint di ogni sessione e budget

Registrare nel passaggio di consegne: revisione iniziale/finale, obiettivo,
file cambiati, prove/esiti reali, condizioni non esercitate, lavoro preesistente
preservato, eventuale commit/push, prossimo passo concreto e criteri di uscita.
Al 10% di quota **se osservabile**, chiudere il lavoro in corso senza iniziare
nuove feature e salvare la memoria. La sessione attuale non dispone di un
misuratore della quota d'abbonamento: nessun arresto automatico al 10% promesso.

## 12. Fonti ufficiali da ricontrollare prima dei gate esterni

- [Apple: submission e requisiti build](https://developer.apple.com/app-store/submitting/)
- [Apple: App Review Guidelines, UGC e privacy](https://developer.apple.com/app-store/review/guidelines/)
- [Apple: cancellazione account](https://developer.apple.com/support/offering-account-deletion-in-your-app/)
- [Apple: App Privacy](https://developer.apple.com/app-store/app-privacy-details/)
- [Apple: informazioni per una review completa](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/)
- [Apple: TestFlight](https://developer.apple.com/testflight/)
- [xtool: progetto ufficiale](https://github.com/xtool-org/xtool)
- [OpenCode: discovery skill](https://opencode.ai/docs/skills/)
- [OpenCode: comandi](https://opencode.ai/docs/commands/)

I requisiti Apple consultati il 14 novembre sono riferimenti correnti, non
garanzie sulla data futura di submission. Il percorso macOS/distribuzione,
la scheda Apple e il cloud non sono stati collaudati in questa sessione.
