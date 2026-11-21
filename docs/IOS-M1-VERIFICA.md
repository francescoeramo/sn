# Collaudo M1 su iPhone — 24 ottobre 2026

<!-- sn-ios-context:start -->
> **Stato iOS al 21 novembre 2026:** M1 chiusa per lo sviluppo; M2 foto e video
> implementati e confermati funzionanti dal proprietario. Viewer privati implementati.
> Video: 20 MB / 20 s; importazione MP4 e HEVC/HDR corretta e verificata su iPhone.
> [Stato](STATO-IOS.md) · [Piano M2](PIANO-IOS-M2.md) · [Ripresa](PROSSIMA-SESSIONE.md)
> Restano VoiceOver, background e matrice cloud multi-account; i verbali datati sotto sono storici.
<!-- sn-ios-context:end -->

## Accettazione del proprietario — 27 ottobre 2026, fine sessione

Il proprietario ha chiesto: «consideralo funzionante, aggiorna i file .md, i push e fermati».
M2.1 è quindi accettata come funzionante per proseguire lo sviluppo. Questa è
un’accettazione esplicita del proprietario: non attesta un nuovo ascolto VoiceOver,
un nuovo audit o una nuova esecuzione dei test. Il rapporto tecnico conserva i
limiti originali. Sessione fermata dopo aggiornamento documentale e push.
Prossimo incremento alla ripresa: **M2.2 — pubblicazione storie foto**.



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
[STATO-IOS.md](STATO-IOS.md).


## Ripresa automatizzata del 26 ottobre

Comando unico: `python scripts/check-ios-m1.py`. Eseguiti con successo 32 XCTest
Linux, 15 controlli modelli, 77 test server/regole, typecheck, lint completo e
build Darwin. Log separati e rapporto JSON locale, arresto al primo errore e
timeout per fase; nessuna installazione o mutazione cloud automatica.
Con il Python del venv pymobiledevice3, `--device-bundle '<bundle-firmato-SN>'`
aggiunge il runner UI sulla build DEBUG già installata.

Ripetuto anche l'audit sul device con `--audit-only`: profilo e fixture corretti,
ma tutti e tre gli audit (scuro, chiaro, testo massimo) riportano rilievi.
[Evidenza](evidence/ios-m1-accessibility-2026-10-26.json). Lo screenshot chiaro
mostra testo leggibile dove alcuni rilievi descrivono colori quasi uguali;
l'incoerenza resta da indagare e non giustifica dichiarare l'audit superato.
Il banner di collaudo è incluso nei rilievi Dynamic Text. Ripristino automatico
di tema, dimensioni e avvio senza fixture completato. Nessuna nuova prova del
picker o ascolto VoiceOver: gate M1 ancora aperto.

## Perimetro ed evidenze

La verifica usa il client SwiftUI reale, Swift 6.4.1, SDK Darwin e xtool su Linux.
Non è una simulazione in browser, né esecuzione del runner XCTest Darwin.

| Prova | Esito acquisito | Confini |
| --- | --- | --- |
| Feed, 85 post con timestamp uguale | Superata: 40 → 80 → 85, tap HID sui pulsanti, fine esplicita e 85 ID unici | Dati sintetici, nessuna scrittura cloud |
| Archivio proprio, 85 post | Superata: 40 → 80 → 85 e fine esplicita nella UI | Stesso trasporto HTTP sintetico |
| Sessione, rete e media reali | Conferme utente e API 200 già registrate | Non prova tutta la matrice MFA/revoca |
| Backend sospeso e ripreso | Sessione conservata durante timeout, recupero automatico senza rilancio | Lettura bootstrap reale via Wi-Fi; nessuna scrittura social |
| Selezione/rimozione foto, limiti avviso | Superati nella logica reale su iOS e Linux | Il controllo rapido del picker nativo resta distinto |
| Ridimensionamento JPEG | Superato su iPhone: massimo 1600 px e meno di 3 MiB | Immagine sintetica, nessuna foto personale nel rapporto |
| Keychain | Salvataggio, lettura e cancellazione superati | Servizio/account di test separati dai token reali |
| Accessibilità e temi | Audit reali eseguiti; rilievi di contrasto, correzione installata da ricontrollare | Non dichiarare conformità o audit senza rilievi |

Rapporti sintetici, senza token o contenuti reali:
- [18 controlli sul dispositivo](evidence/ios-m1-device-2026-10-24.json).
- [Paginazione SwiftUI con HID](evidence/ios-m1-pagination-2026-10-24.json).
- [Recupero della connessione reale](evidence/ios-m1-network-2026-10-24.json).

## Difetto riprodotto e corretto

Il feed usava soltanto `created_at` come cursore. Con 85 post alla stessa data,
la seconda pagina risultava vuota e 45 post venivano saltati. Il test HTTP sul
client reale ha fallito prima della correzione (40 invece di 80/85), poi superato.

Bootstrap e pagina post ora restituiscono anche `nextPostId`; iOS invia
`before` + `post_id`. Il server valida entrambi e ordina per data e UUID; la
continuazione usa il confronto lessicografico. Il vecchio `before` a sola data
resta accettato per il web. Nessuna migrazione, modifica cloud o cambio E2EE.

## Automazione ripetibile

Dalla root:

```bash
bash scripts/check-ios-session.sh
swiftc -module-cache-path /tmp/sn-swift-model-cache ios/SN/Models/Session.swift ios/SN/Models/Feed.swift ios/ContractChecks/main.swift -o /tmp/sn-ios-model-contract
/tmp/sn-ios-model-contract
npm test -- tests/native-social.test.ts tests/native-auth.test.ts tests/security-api.test.ts tests/rules.test.ts
```

Risultati: **32 XCTest Linux**, **15 controlli modelli** e **77 test server/regole**.
Lo shim Combine verifica valori e logica, non SwiftUI. I nuovi test includono il
vero `APIClient` e URLSession con URLProtocol sintetico: non sono richieste cloud.

Su iPhone con build DEBUG, avvio esplicito tramite CoreDevice:

- `SN_RUN_M1_CHECKS=1`: esegue 18 controlli su un coordinatore separato e salva
  `Documents/m1-device-checks.json`, estraibile via `pymobiledevice3 apps pull`.
- `SN_M1_UI_FIXTURE=1`: apre le stesse viste con 85 post locali; Keychain reale
  non letto, preferenze separate e host riservato `sn-m1.invalid` intercettato.
  Il segnale visibile «Collaudo M1 · dati locali» distingue il test dall'account.

Il controllo UI usa gli strumenti installati, senza Xcode o WebDriverAgent:

```bash
/home/fra/pymobile3-venv/bin/python scripts/check-ios-m1-device.py --bundle '<bundle-firmato-SN>'
```

Serve iPhone sbloccato, in verticale e lasciato libero durante il test. Il runner
usa CoreDevice HID, l'albero AX e OCR locale per premere il pulsante visibile;
controlla presenza del segnale di collaudo e tab selezionato. `--audit-only`
ripete soltanto le verifiche visuali. Le catture rimangono in una cartella locale
ignorata da Git. Una schermata di un'altra app invalida il campione: non attribuirne
i rilievi a SN e non conservarne le catture. Font, tema e account normale vanno
ripristinati al termine. La modalità di collaudo è esclusa dalle build release.

## Limiti ancora aperti

I risultati dei test sintetici non attestano policy cloud, carico o concorrenza
multiutente. La verifica VoiceOver tramite semantica AX non equivale all'ascolto
integrale con lettore di schermo. L'esito finale degli audit e del composer nativo
va registrato prima di dichiarare chiusa la regressione M1.

Ultimo stato: correzione contrasto installata (Verifying 100%). Composer aperto
via HID e ispezionato. Nuovo audit, cambio rapido nel picker e ascolto VoiceOver
completo ancora aperti: M1 non dichiarata interamente collaudata.
