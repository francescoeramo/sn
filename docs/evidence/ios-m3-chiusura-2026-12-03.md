# M3 iOS — completamento dello sviluppo, 3 dicembre 2026

| Incremento | Percorso disponibile |
| --- | --- |
| M3.1 | Profilo proprio e altrui, relazioni, richieste e Profilo → Account bloccati. |
| M3.2 | Dettaglio del post, commenti e risposte, reazioni private, salvati e ricerca. |
| M3.3 | Pubblicazione avanzata, voto, inviti e contributi agli album condivisi. |
| M3.4 | Notifiche interne, stato letto, menzioni, apertura di eventi e conversazioni, condivisioni di post e commenti verso cerchie e chat dirette. |

## Contratto del completamento

- Account bloccati legge le righe del chiamante con cursore UUID e riusa lo
  sblocco esplicito. RLS nasconde il profilo bloccato. La schermata mostra
  il suo identificativo, anche nella conferma. Le relazioni precedenti
  si possono ricostruire usando i normali controlli del profilo.
- I destinatari disponibili sono contatti reciproci e cerchie attive. Entrambi
  gli elenchi sono paginati. La scrittura riusa l’operazione web e le policy
  sulle condivisioni. Quando la risposta è incerta l’invio si ferma.
- Condivisioni in chat e cerchia rilegge l’autorizzazione e verifica che
  il post o il commento di origine sia ancora visibile. Quando si condivide
  un commento, il destinatario apre il post con la sezione commenti.
  La nota è un dato della condivisione e segue le regole del sito. La UI
  indica che la nota non è cifrata end-to-end.
- I riferimenti nelle notifiche usano RLS. L’evento viene riletto e mostra
  data, luogo, descrizione e annullamento. La chat diretta apre il contatto
  con i consueti passaggi di registrazione del dispositivo e verifica delle
  chiavi. Le notifiche di gruppo aprono la scheda del gruppo verificando
  l’appartenenza. I messaggi di gruppo cifrati fanno parte di M4.3.
- Gli endpoint aggiunti mantengono bearer verificato, MFA quando richiesta,
  RLS del chiamante e risposte no-store. Il database usa lo schema già
  distribuito, senza migrazioni nuove.

## Collaudo

Il runner `scripts/check-ios-person.py --m3` ha superato 29 controlli
sintetici per sblocco, condivisione singola e apertura delle notifiche di
evento, gruppo e chat diretta. Tema e avvio normale ripristinati.

Durante la regressione dell’album il tocco attivava la reazione invece
dell’album. L’album si apre ora con un pulsante nella barra del post e
una scheda dedicata con navigazione propria. Sul runtime aggiornato la
prova di aggiunta e rimozione foto ha superato tutti gli 11 controlli.
Un’installazione intermedia ha raggiunto il timeout in attesa della
callback finale. L’installazione USB successiva ha restituito
`Verifying 100%`. La scheda aggiornata è stata osservata su iPhone.

Le suite concluse con esito positivo raccolgono 527 controlli sintetici
su iPhone. Comprendono commenti, reazioni, salvati, ricerca, voto,
relazioni, cerchie, album, inviti agli album, chat diretta e compositore avanzato anche a
testo massimo. La build più recente ha superato la compilazione Darwin
e l’installazione USB con `Verifying 100%`.

Il test dei permessi album aveva rilevato la chiusura dell’intero album
dopo il salvataggio. L’editor ora è una schermata nello stesso percorso
di navigazione dei collaboratori. La prova finale su iPhone è arrivata al salvataggio, ma l’asserzione
sulla singola scrittura e sulla rilettura è fallita. La verifica dei
permessi album resta quindi aperta. La sessione termina su indicazione del
proprietario al 10% di quota.

[Esiti locali e CI](../TEST-RESULTS.md). Restano distinti il collaudo con
account Supabase reali, il picker album con la libreria del proprietario
e l’ascolto VoiceOver dei nuovi percorsi.
