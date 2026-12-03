# Notifiche e menzioni iOS — 3 dicembre 2026

Il flusso Profilo → Notifiche fa parte di M3.4. Mostra tipo, data e stato
dell’avviso. Se il profilo associato è leggibile secondo RLS, il nome apre
la schermata profilo esistente. Se la notifica è associata a un post visibile,
si può aprire il dettaglio. Il server rivaluta scadenza e autorizzazione
all’apertura. La vista rilegge al ritorno in primo piano e al refresh.

| API | Contratto |
| --- | --- |
| `GET /api/native/notifications` | 40 righe più una di controllo, ordinate per data e UUID decrescenti. Parametri `before` e `id` in coppia. Identità del destinatario derivata dal bearer e profilo autore opzionale. |
| `GET /api/native/post/detail` | Carica un post visibile e attivo per UUID, con gli stessi campi della ricerca. |
| `POST /api/native/notifications` | Solo UUID `id`. Imposta lo stato letto della riga del destinatario autenticato. Ripetere l’azione lascia lo stato invariato. |
| `GET /api/native/mention-preference` | Valore privato del chiamante. Il valore predefinito è abilitato, come sul web. |
| `POST /api/native/mention-preference` | Solo booleano `enabled`. Riusa l’operazione del sito con l’identità verificata. |

Tutte le risposte usano no-store. Gli endpoint richiedono bearer, MFA quando
prevista e RLS del chiamante. Il client richiede un’azione esplicita per
scrivere, esegue un invio e rilegge dopo un esito ambiguo. Nessuna migrazione.

## Risposte ai commenti

M3.2 aggiunge Rispondi nel compositore esistente. `POST /api/native/post/comments`
accetta `parent_id` facoltativo e usa il trigger che convalida visibilità e
appartenenza allo stesso post. `GET` legge i riferimenti dei commenti della
pagina e carica in una sola query i relativi originali visibili via RLS.
La risposta contiene il contesto corrente del commento originale quando
disponibile. Il testo salvato in `quote` rimane fuori dalla risposta nativa.
L’elenco resta cronologico inverso e paginato. Nessuna migrazione.

## Verifiche del primo incremento

Per le prove successive su iPhone e la chiusura dello sviluppo M3 vedere il
[verbale M3](ios-m3-chiusura-2026-12-03.md).

- Lint, typecheck e 277 test in 18 file superati. Test route per bearer, MFA, paginazione con timestamp identici, destinatario
  e input ammessi. PGlite verifica che un account distinto non possa leggere o
  alterare la notifica del destinatario.
- 127 XCTest Linux superati. Il trasporto sintetico verifica pagina e cursore,
  lettura confermata, apertura del post, valore delle menzioni dopo la scrittura e invio di una
  risposta al commento selezionato.
- `xtool dev build` riuscita su Linux con target Darwin.
- La suite PGlite include il test viewer M2 con autore, viewer e terzo,
  iscrizione idempotente, blocco e scadenza. La matrice dei viewer su
  Supabase resta aperta.
- Restano build web di produzione, installazione e runtime iPhone della nuova
  build, VoiceOver e collaudo con account Supabase autorizzati. La quota residua
  del servizio non è osservabile.
