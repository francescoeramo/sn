# Profili degli autori iOS — 26 novembre 2026

## Contratto

Aprire il nome di un autore nel feed; leggere nome, username, biografia e stato
privato, quindi i soli post ordinari accessibili. Caricamento deliberato delle
pagine precedenti, fine esplicita, errore con Riprova e stato senza post.
Nessuna ricerca globale, scrittura follow, nuova migrazione o modifica cloud.

## Implementazione

- GET native/person: UUID validato, bearer obbligatorio, identità/MFA e RLS del
  chiamante, sole colonne id/username/display_name/bio/is_private, no-store.
- GET native/person/posts: profilo ricontrollato a ogni pagina; riuso dell’archivio
  proprio con target diverso solo nel percorso nativo ristretto. profile/posts
  continua a ignorare target esterni. Pagine 40+1 e cursore data/UUID, solo post
  ordinari, filtro scadenza e assenza di cerchia; visibilità post/media via RLS.
- APIClient/PersonTimeline/PersonProfileView: stato visitato isolato dal proprio
  archivio; deduplicazione, fine finestra, errori che eliminano pagine precedenti,
  pulizia su uscita/background e rilettura al foreground. Nessuna persistenza.
- Il coordinatore usa il refresh single-flight e l’epoch esistenti. Un nuovo test
  ha riprodotto un errore trasporto tardivo dopo logout che impostava offline e
  messaggio; aggiunto controllo epoch nei catch del nuovo percorso. Test rosso
  prima e verde dopo il fix; nessuna modifica ai flussi di accesso.
- PostRow condivisa, nome autore navigabile con target minimo 44 pt; controlli
  SwiftUI, colori semantici, stili Dynamic Type, titoli/ritorno di sistema.
- Fixture DEBUG estesa con persona, pagine ridotte, stato vuoto e 404 sintetico.
  Il banner di collaudo è tenuto fuori dalla navigazione e con dimensione limitata;
  questa modifica vale soltanto per il trasporto di prova .invalid.

## Ripristino rete

Il proprietario ha segnalato «Connessione assente». Osservati backend inattivo,
nessun listener :3000 e vecchio host 192.168.1.251 non più assegnato. L’interfaccia
Wi-Fi autorizzata wlo1 ora ha 192.168.1.11. Eseguito preparatore esistente con
--interface wlo1 --host 192.168.1.11, senza cambio rete/firewall/provider.
Backend pronto, 401 senza credenziali, endpoint e specifica eccezione ATS
riallineati. Build/installazione USB Verifying 100%; il proprietario conferma
«Sì, ora funziona». Non equivale a una nuova prova di salvataggio o VoiceOver.

## Prove automatiche

- bash scripts/check-ios-session.sh: 95 XCTest Linux, zero errori; logica reale,
  HTTP sintetico e shim Combine, non SwiftUI/Keychain/Darwin.
- npm run typecheck e npm run lint: passati.
- npm test: 224 test in 15 file passati. Nuovi test API per bearer/MFA, UUID,
  profilo indisponibile, header no-store e paginazione. PGlite verifica metadati e
  post per privato, richiesta pendente, approvazione, revoca e blocco; è database
  embedded, non una prova cloud con account reali.
- npm run build: primo tentativo fermato dall’avviso sicurezza dipendenze Next;
  secondo riuscito senza modifica dipendenze. Avviso da valutare separatamente.
- xtool dev build: build Darwin riuscita con toolchain esistente.
- Installazione via copia ufficiale xtool 1.24.0, checksum documentato verificato;
  Verifying 100% prima dei collaudi. Nessuna credenziale letta o modificata.
- graphify update .: eseguito; output e cache preesistenti preservati separati.
- git diff --check sui percorsi coinvolti: passato.

## Prove iPhone e limiti

Runner: scripts/check-ios-person.py con Python pymobiledevice3 documentato.
Solo fixture .invalid, OCR/HID con marker riconosciuto prima di ogni gesto;
nessuna scansione AX di contenuti, galleria personale o pubblicazione reale.
AccessibilityAudit è usato soltanto per impostare/rileggere Dynamic Type con
connessione mantenuta fino al ripristino. Screenshot in .impeccable/review/person-profile/,
non versionati. Rapporto sintetico JSON omonimo con gli esiti realmente ottenuti.

Run finale: **45 controlli UI passati**, tema chiaro/scuro, pagine successive,
fine esplicita, massimo Dynamic Type applicato/riletto e ripristinato, stato vuoto,
404 con Riprova e ritorno al feed tramite pulsante nativo. Tema iniziale e avvio
normale ripristinati. Le catture finali sono state ispezionate; il banner separato
non copre più la navigazione né la prima riga. Il gesto dal bordo non è attestato
come passato: un tentativo sintetico non ha prodotto la navigazione attesa, e il
runner finale verifica il pulsante di sistema. Non attribuire tale esito al
riconoscitore nativo senza una prova manuale.

I primi tentativi hanno rilevato limiti del driver: OCR del banner, sovrapposizione
del banner DEBUG al ritorno e selezione OCR del pulsante. Catture non riconosciute
scartate; nessun gesto dopo marker assente. Corretto il layout della fixture,
dimensione del testo di collaudo e ritorno tramite pulsante nativo. Non sono stati
attribuiti al server o all’app normale difetti presenti soltanto nelle fixture.

Restano manuali ascolto VoiceOver e prova multi-account su backend reale;
il proprietario è lontano dal telefono e non sono richieste interazioni ora.
La revoca non è push: i controlli avvengono sulle letture, sul refresh e al
foreground. Il percorso immagini conserva la cache privata RAM esistente.
Non attestare parità iOS completa, TestFlight o rilascio pubblico.
Quota residua del servizio non osservabile.

## Revisione finale

Revisore Impeccable: **ship** per la sola estensione nativa e le sei catture
richieste. Nessuna correzione materiale residua nel perimetro esaminato;
navigazione libera e prima riga completa anche al testo massimo. Esenzione
esplicita dal nuovo concept: estensione del sistema SwiftUI esistente, nessuna
nuova identità o modifica DESIGN. Il verdetto non certifica VoiceOver o cloud. Il documenter ha confrontato i
componenti e le sei catture con il sistema nativo esistente: estensione coerente,
nessun nuovo file DESIGN o cambiamento dei token necessario.

## Prossimo incremento

M3.1 relazioni: follow/richieste/annullamento, con operazioni esplicite e lettura
dello stato dopo esito ambiguo. Conservare le API e il profilo proprio esistenti;
nessun reinvio cieco delle scritture. Il backend locale deve restare raggiungibile
all’host della build; verificare l’indirizzo prima della prossima installazione.

## Conferma successiva del proprietario

Dopo la consegna il proprietario dichiara «il voiceover funziona». Conferma
manuale ricevuta per proseguire; nessuna nuova esecuzione di test o certificazione
di accessibilità implicita. Le prove multi-account sul backend reale restano
aperte: i test PGlite non attestano il flusso completo cloud.
