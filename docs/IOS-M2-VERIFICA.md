# Verifica storie native M2 — 21 novembre 2026

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 3 dicembre 2026.** M2 è implementata e il proprietario ha
> confermato il player. Resta il collaudo Supabase multi-account dei viewer.
> M3.4 include notifiche interne e preferenza sulle menzioni. [Stato e verifiche](STATO-IOS.md) · [Ripresa](PROSSIMA-SESSIONE.md)
<!-- sn-ios-context:end -->

## Stato al 3 dicembre 2026

M2.1–M2.4 implementate. Il proprietario ha confermato foto, video, audio,
pausa/ripresa, ritorno dal background e VoiceOver del player. Per
l’accettazione completa restano privacy, revoca e scadenza dei viewer con
account distinti sullo stesso ambiente Supabase. Il test locale con autore,
viewer e terzo è passato. I paragrafi e la matrice sotto conservano la prova
storica del 21 novembre. [Stato e conferme successive](STATO-IOS.md).

## Conferma del proprietario

Dopo il fix di importazione il proprietario conferma «ok funziona» sul video
reale; la pubblicazione/visione foto era già confermata. Verifica finale locale:
217 test server e 82 XCTest Linux passati; diagnostica finale iPhone 52 controlli.
[Verbale](evidence/ios-m2-owner-acceptance-2026-11-21.md). Restano prove specifiche
VoiceOver, background e viewer cloud multi-account; M2 non certificata integralmente.

## Regressione importazione video

Corretto il file temporaneo `.source` del picker: l’importazione ora mantiene
un’estensione video riconosciuta e nome casuale. Due nuove prove iPhone
MP4/MOV HEVC-HDR passano attraverso `StoryMovie.importFile`; totale 52 controlli
interni superati. Queste prove correggono il mancato passaggio dal picker nei
test precedenti; la selezione reale dalla libreria resta manuale.

## Aggiornamento limite video

Il limite corrente è 20 MB (20.000.000 byte), applicato anche a `sndb` con
autorizzazione del proprietario. Foto a 3 MiB e quote aggregate invariate.
Build aggiornata installata e 50 controlli interni iPhone superati; prova
video reale da ripetere. Le prove precedenti sotto precedono questo aumento.

## Contratto implementato

- Foto JPEG e video MP4 pubblicati da `POST /api/native/story`: bearer/MFA,
  proprietà del media tramite RLS, validazione comune, quote/scadenza esistenti.
- Client video: sorgente fino a 64 MiB, durata entro 20 secondi, conversione
  cancellabile fuori UI in MP4 H.264 con preset 640×480, risultato entro 20 MB. Non vengono
  troncati filmati lunghi. Il server verifica byte/MIME e proprietà; non decodifica
  il filmato e non certifica la durata dichiarata dal client.
- Riproduzione da byte scaricati via bearer, in un file temporaneo con protezione
  completa ed esclusione dal backup. Nessun URL pubblico/token in query per AVPlayer.
  Pulizia a chiusura, Nascondi, background, scadenza e invalidazione; ripulitura
  dei residui nel solo contenitore temporaneo SN al successivo avvio.
- Consenso prima del download. Timer e ricevuta richiedono media nell'area visibile;
  per il video il layer deve avere il fotogramma pronto. Audio inizialmente muto,
  pausa/pressione/foreground e fine filmato gestiti; nessun avanzamento con VoiceOver.
- `POST /api/native/story/view` deriva il viewer dall'identità; ignora le storie
  proprie e riusa l'upsert senza duplicati. Una risposta ambigua non viene ritentata
  automaticamente; lo stato visto è applicato al riordino dopo chiusura del player.
- `GET /api/native/story/viewers`: autore verificato, pagina 40+1, cursore
  viewed_at/viewer_id, profilo minimo e RLS. Nessun contatore pubblico.
- `GET /api/native/story?story_id=...`: rivaluta RLS/scadenza all'apertura,
  in foreground e ogni 15 secondi mentre il player è aperto. Un rifiuto rimuove
  contenuto, cache RAM della storia e viewer. La revoca non è un canale realtime:
  tra due controlli può trascorrere fino a questo intervallo.

## Matrice del punto 6

| Caso | Prova disponibile | Limite o gate manuale |
| --- | --- | --- |
| Bearer/cookie/MFA | Test HTTP nuovi endpoint e regressioni native/web | Trasporto sintetico; nessuna nuova scansione account cloud |
| Visibilità/proprietà | Query con owner/author espliciti; PGlite con autore, viewer e terzo | Ruoli reali cloud e revoche concorrenti multi-account non attestati |
| Pagine con timestamp uguale | 40 → 80 → 85, nessun duplicato e fine esplicita, Swift e diagnostica iPhone | Nessuna creazione di 85 storie nel cloud |
| Avviso e media fuori schermo | Gating del player, test policy e runner UI dedicato | Esiti finali nei rapporti JSON |
| Player | Decoder/exporter, pausa/posizione, audio e fine video nella diagnostica iPhone; runner UI | Background reale e ascolto VoiceOver restano distinti |
| Scadenza | Clock controllato; RLS PGlite nasconde ricevute scadute; cleanup nel player | Scadenza cloud osservata dopo attesa reale non attestata |
| Logout/concorrenza | Epoch, risposte tardive, selezioni superate e scritture senza retry nei test Swift | Nessun logout automatizzato di account reale |
| Pubblicazione | JPEG M2.2 confermata dal proprietario; limiti e cancellazione video testati su iPhone | Flusso video corretto confermato dal proprietario; dettagli audio/background da attestare |
| Viewer | Upsert idempotente, viewer falsificato ignorato, autore vincolato; blocco/scadenza/cascade in PGlite | Due account reali autorizzati non usati come fixture |
| Accessibilità | Controlli nativi etichettati, Dynamic Type e chiaro/scuro da fixture | VoiceOver del player aggiornato deve essere realmente ascoltato |
| Compatibilità | Suite server completa, Swift, build web/Darwin e regressione foto | Non equivale a TestFlight/Release |

## Prove e ripresa

82 XCTest Linux con shim Combine, 213 test server/regole (64 Postgres embedded),
lint/typecheck e build Darwin riusciti. `npm run check` ha concluso test e
compilazione ma Next ha interrotto la build con la segnalazione sicurezza della
versione installata; `npm run build` ripetuta è riuscita. Dipendenze invariate.
Installazione USB conclusa con Verifying 100%. Su iPhone: 50 controlli interni,
80 UI video/viewer, 28 fuori schermo, 28 foto scuro, 28 foto chiaro e 56 composer
foto superati. App normale e preferenze ripristinate; telefono lasciato al
proprietario per le prove manuali richieste.
La quota residua del servizio non è osservabile.

Comandi device con Python del venv pymobiledevice3:
- `scripts/check-ios-probe.py`: diagnostica interna.
- `scripts/check-ios-m2-video.py`: player video, consenso, ricevuta e viewer.
- Lo stesso runner con `--offscreen`: nessuna ricevuta per media fuori schermo.
- `scripts/check-ios-m2-player.py`: regressione foto e Dynamic Type.
- `scripts/check-ios-m2-composer.py`: regressione composer foto.

Sono fixture riservate `.invalid` con contenuti sintetici; ogni cattura/tocco
richiede prima il marcatore e ogni run ripristina app normale e preferenze.
Picker personale e pubblicazione reale non sono automatizzati; il proprietario ha confermato il flusso video corretto. Esiti effettivi,
build/installazione e gate in `evidence/ios-m2-video-views-2026-11-21.json`.
