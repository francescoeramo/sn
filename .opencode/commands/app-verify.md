---
description: Verifica un cambiamento con i runner esistenti senza allargare lo scope
---

Carica app-development e, se disponibile, verify-and-stop. Individua i file
esplicitamente coinvolti e i criteri di accettazione. Esegui soltanto i gate
pertinenti già disponibili. Per UI usa fixture sintetiche e sessione dedicata.
Non aprire .env, chiavi, token, config provider/auth o log privati.
Riporta comandi, risultati, skip e limiti distinguendo locale, build e runtime.
Non implementare nuove feature o modificare il cloud.

$ARGUMENTS
