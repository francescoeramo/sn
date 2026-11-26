# Pubblicazione avanzata iOS — 26 novembre 2026

## Contratto

Richiesta del proprietario: push del checkpoint relazioni, implementazione della
pubblicazione avanzata e secondo push con documentazione e ingressi Antigravity.
Base `a0f1001`, già pubblicata su origin/main prima di questo incremento.

Dal pulsante di composizione del feed si pubblicano:

- testo e avviso contenuti esistenti;
- carousel fino a 10 foto JPEG, ordine modificabile, rimozione, descrizione
  VoiceOver entro 300 e didascalia entro 2200 caratteri UTF-16 per foto;
- sondaggi con domanda nel corpo, 2–4 risposte distinte entro 100 caratteri,
  durata 1 ora/24 ore/3 giorni/7 giorni oppure senza scadenza;
- post aperti alle collaborazioni, con massimo 10 inviti a contatti reciproci
  accettati. Nessuna collaborazione su sondaggi o post nelle cerchie.

Avanzamento ed errori restano visibili sopra il modulo durante lo scorrimento.
Dopo un esito incerto il comando diventa Chiudi, senza promettere lo scarto
di un contenuto potenzialmente già creato.

La selezione multipla sostituisce le foto precedenti; annullare il picker non
le cancella. I caricamenti già confermati restano nella bozza dopo un errore,
assieme all'ordine e ai metadati. Nessun invio finché un allegato non è pronto.
Le storie conservano il percorso foto/video singolo e i limiti precedenti.

## Percorso e sicurezza

`ComposePostView` → `PostDraft` → `AuthCoordinator.sendPost` → `NewPost` →
`POST /api/native/post` → `postInput`/`mutate`. L'endpoint esistente mantiene
bearer, MFA, no-store e identità derivata dalla sessione. Il solo native/post
accetta JSON fino a 192 KB, per dieci didascalie Unicode complete anche con
escape JSON; gli altri endpoint conservano 24 KB. Superamento del limite:
413 prima di mutate, verificato nei test. Nessun ampliamento
all'allowlist o fallback cookie. Le quote cumulative restano sul caricamento
server esistente, senza nuovi limiti o aggiramenti lato client.

Carousel usa `post_media`; sondaggi usano la RPC atomica `create_poll`;
collaborazioni e inviti usano `open_collaboration`/`invite_collaborator`, con
controlli del dominio esistente. Nessuna nuova migrazione o modifica cloud.
La creazione di post/media/inviti comprende più operazioni: un errore dopo
l'inserimento del post viene restituito come 500, quindi esito potenzialmente
commesso. L'app blocca il reinvio e chiede di controllare il feed. Non promettere
atomicità del carousel o degli inviti, rollback o pubblicazione idempotente.

Il bootstrap legge le due direzioni dei soli follow del chiamante per ricavare
i contatti reciproci. Include colonne minime per didascalie e opzioni dei
sondaggi; gli archivi dei profili includono le stesse opzioni con RLS invariata.
Il feed mostra tutte le foto nell'ordine e le didascalie; mostra domanda/opzioni
del sondaggio. Voto/risultati e gestione successiva degli album restano web.

## Verifiche

- `bash scripts/check-ios-session.sh`: 108 XCTest Linux con shim Combine, zero errori.
- `npm test`: 245 test server/regole in 17 file; typecheck e lint passati.
- Build web finale passata; tentativi precedenti fermati dall'avviso dipendenze
  Next, senza aggiornamenti automatici. Build Darwin finale passata.
- Installazione finale xtool 1.24.0: **Verifying 100%**. Nuovi percorsi osservati
  al runtime su fixture sintetiche; ambiente locale pronto a 192.168.1.11.
- Suite UI complete: carousel 106 controlli e collaborazione 72, in chiaro/scuro.
  Ordine cambiato davvero dai pulsanti, metadati coerenti, caricamenti distinti
  e un solo invio. Impostazioni e app normale ripristinate in tutti i report.
- Le ultime suite poll/lost non sono interamente passate: copertura insufficiente
  del terzo valore a testo massimo e riconoscimento OCR di Chiudi in tema chiaro.
  Il runner è stato corretto, ma non ripetuto dopo lo stop richiesto dal proprietario.
  Conservati gli esiti effettivi, senza trasformarli in test passati.
- Revisione indipendente `advanced_finish_review`: **recapture**, non ship.
  Confermate visivamente le correzioni del messaggio incerto in entrambi i temi
  e delle risposte multilinea nel tema scuro. Durata adattiva confermata dal
  sorgente; restano da catturare durata completa, aggiunta/rimozione risposte e
  riordino a testo massimo. Nessun altro difetto di implementazione segnalato.

Il proprietario ha chiesto di fermare le ripetizioni, conservare le verifiche
importanti già svolte, aggiornare i file e fare push. Nessun ulteriore ciclo UI.
[Esiti strutturati](ios-advanced-publishing-2026-11-26.json).
Catture sintetiche locali: `.impeccable/review/advanced-finish/` e cartelle dei
quattro runner. Il sistema nativo esistente è preservato; nessun nuovo DESIGN.md.
La presentazione Feed aggiunta ha revisione sorgente e regressione del decoder,
non una cattura runtime dedicata. Linux non esegue SwiftUI/Keychain/Darwin.


## Limiti e ripresa

Questo incremento copre la pubblicazione, non chiude la parità completa M3.3.
Restano voto/risultati nativi, accettazione/rifiuto degli inviti, contributi e
permessi/revoche degli album. Prove reali cloud multi-account e ascolto
VoiceOver dei nuovi controlli non attestati; la conferma VoiceOver precedente
resta valida solo per il suo ambito. Nessun accesso automatico alla galleria,
post reale, invito reale, deploy cloud, TestFlight o App Store.

Prossimo incremento di prodotto: M3.2 dettaglio post/commenti/reazioni/salvati;
prima definire un singolo contratto completo. La gestione globale dei blocchi
rimane aperta e deve rispettare RLS. Quota residua del servizio non osservabile.
