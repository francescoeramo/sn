# Modifica del proprio profilo — 24 novembre 2026

## Contratto e confine

Prima fetta di M3.1: aprire Profilo → Modifica profilo, leggere i dati aggiornati,
modificare nome/biografia, salvare e vedere il risultato nel profilo/feed.
Nome obbligatorio entro 60 unità UTF-16, bio facoltativa entro 300, trim come web.
Username, privacy, connessioni, profili altrui e follow restano incrementi successivi.
Nessuna migrazione, nuova dipendenza, modifica cloud o pubblicazione di contenuti.
La conferma del proprietario chiude i gate manuali audio/pausa/background/VoiceOver
M2; non attesta viewer cloud multi-account, scadenza reale o parità completa.

## Implementazione

- Schema testo condiviso `profileTextInput` riusato dalla mutazione profilo web.
- GET/POST nativi ristretti: bearer prima dell'identità, MFA/RLS, ID del chiamante,
  colonne esplicite, no-store; nessun fallback cookie. POST rifiuta campi aggiuntivi.
- Swift: API, coordinatore e form con limiti, contatori accessibili, caricamento,
  conferma scarto e bozza conservata negli errori. Nessuna persistenza della bozza.
- Esito perso/non decodificabile: Salva bloccato; Rileggi il profilo sostituisce
  esplicitamente la bozza con i dati server. Nessun reinvio automatico.
- Salvataggio single-flight, epoch logout e generazione bootstrap; nessuna risposta
  precedente può ripristinare la sessione o sovrascrivere il profilo appena salvato.
- Wi-Fi già autorizzato: preparatore su `wlo1`, host `192.168.1.251`, backend
  pronto con 401 senza token. Endpoint/ATS della build allineati. La risposta
  locale non prova il percorso iPhone → backend.

## Prove eseguite

- `npm test`: 220 test server/regole passati, inclusi RLS embedded esistenti.
- `npm run typecheck`, `npm run lint`: passati.
- `bash scripts/check-ios-session.sh`: 89 test passati; codice reale,
  trasporto sintetico e shim Combine, non SwiftUI/Keychain/Darwin.
- `xtool dev build`: build finale passata (7,48 s).
- `npm run build`: fermata dal controllo di sicurezza delle dipendenze Next,
  exit 1; non attestata come passata e nessun aggiornamento automatico eseguito.
- `graphify update .`: completato (2578 nodi, 5999 archi); il parser segnala
  estrazione parziale di `AuthCoordinatorTests.swift`, nessun errore nei test Swift.
- `git diff --check` sui file coinvolti: passato.
- `xtool dev run --usb`: build riuscita, installazione fermata prima della firma
  con «Please log in with xtool auth before running this command».
- Nessuna nuova prova UI o runtime della modifica profilo sul telefono attestata.

## Ripresa

Completare accesso Apple sul computer con `xtool auth`; nessuna credenziale in chat.
Reinstallare via USB e richiedere Verifying 100%. Poi fixture sintetica del form
in chiaro/scuro, testo massimo, salvataggio/scarto/errore e avvio normale ripristinato.
Solo dopo collaudare manualmente una modifica sul proprio account autorizzato.
Non ripetere M0.5 o i vecchi test M2 senza regressione.
Quota residua non osservabile. Modifiche/cache Graphify preesistenti preservate.

## Ripristino strumento di accesso

Il tentativo del proprietario con il comando predefinito ha restituito HTTP 401,
`finishMachineProvisioning`, codice -29003, «possible environment mismatch».
Non prova un errore della password. Il binario predefinito è il vecchio commit
f0a1f90; la copia 1.24.0 usata il 21 novembre in /tmp non era più presente.
Ripristinata da GitHub ufficiale la stessa AppImage 1.24.0; SHA-256 verificato:
`dbfd9d7216f077c84c171b688c4173c37c23ca76bf7fd185d1a9ae8a53dab59f`.
Versione e help verificati. Nessuna cancellazione di sessioni/configurazioni,
nessun accesso a credenziali e nessuna modifica della toolchain di build.
Comando corretto da eseguire localmente:
`/tmp/sn-xtool124/squashfs-root/AppRun auth login`.
La causa specifica del -29003 resta da confermare col nuovo tentativo;
non attribuire il successo alla sola sostituzione del binario.

## Esito finale installazione e UI

Il proprietario ha completato l’accesso con xtool 1.24.0. Prima installazione
USB verificata al 100%; dopo correzione della sola fixture, build finale (5,23 s)
e seconda installazione anch’essa Verifying 100%, exit 0. Il secondo installer
ha atteso dopo trasferimento 100%; la verifica è terminata dopo che il proprietario
ha lasciato il telefono sbloccato sulla Home. Non è una diagnosi della causa.

La prima cattura della fixture conteneva anche una superficie personale: nessun
tocco eseguito, cattura eliminata, prova fermata e app normale ripristinata.
Dopo conferma del proprietario sulla superficie a schermo intero, ripresa con
controllo formato verticale e marker sintetico. Soltanto catture di SN conservate
localmente; nessuna galleria o scrittura sull’account reale.

La prova ha individuato un difetto nella fixture HTTP: iOS consegna il corpo come
stream, mentre la fixture leggeva solo httpBody. Ora gestisce entrambi con limite
24 KB e conserva in memoria il profilo sintetico aggiornato. La risposta reale
server non è stata modificata. Test HTTP rafforzato sul valore restituito; 89
XCTest Linux ancora passati dopo la correzione. Grafo aggiornato dopo il codice.

UI verificata con OCR/HID e ispezione visiva di dati .invalid: modifica da
«Collaudo M1» a «Collaudo M1x», valore aggiornato nel profilo e riletto nel form;
61/60 con messaggio di validazione e Salva disabilitato; conferma scarto e ritorno
al nome già salvato; form chiaro/scuro leggibile. Tema iniziale e avvio normale
ripristinati nel finally del driver locale `/tmp/sn-profile-ui.py`.
Il file JSON omonimo raccoglie otto controlli e i limiti della prova. Le catture
sono in `.impeccable/review/profile-edit-2026-11-24/`, escluse da Git.
I primi nomi di cattura non attestano da soli l’esito: le verifiche finali usano
`final-saved`, `final-discard-dialog`, `final-after-discard`, `final-editor-light`.

Nessuna nuova prova manuale di VoiceOver, massimo Dynamic Type del form, errore
UI di salvataggio o scrittura su account reale. Errori/concorrenza sono coperti
nei test Swift/HTTP. La sezione Ripresa sopra descrive il blocco iniziale risolto.
Prossimo passo: conferma manuale Profilo → matita → modifica nome/biografia →
Salva; poi il successivo incremento di M3.1 (profili altrui/relazioni).
