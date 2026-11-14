---
description: Riprendi SN dallo stato corrente senza ripetere le tappe concluse
---

Carica app-development e sn-ios-xtool. Leggi AGENTS.md, tutto
docs/MANUALE-PROGETTO.md, docs/PROSSIMA-SESSIONE.md e docs/STATO-IOS.md.
Per la visione fino al rilascio usa docs/PERCORSO-APP-STORE.md.
M0/M0.5 conclusi, M1 chiusa per lo sviluppo, M2.1 accettata il 27 ottobre:
il prossimo incremento è M2.2 pubblicazione storie foto, salvo stato successivo.
Le vecchie istruzioni M1 nei prompt storici non prevalgono sulla memoria corrente.
Implementa un solo incremento coerente con la richiesta, con test mirati e build
xtool se cambia Swift. Preserva bearer/MFA/RLS, Origin web e no-store.
Non leggere, analizzare o versionare .env, credenziali, chiavi, token privati,
configurazioni provider/auth o file di firma. Non modificare il cloud per effetto
di questo comando. Distingui test Linux, build, installazione e runtime iPhone.
Salva il checkpoint e fermati al 10% se la quota è effettivamente osservabile.

$ARGUMENTS
