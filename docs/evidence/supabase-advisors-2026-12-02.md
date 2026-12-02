# Revisione degli advisor Supabase — 2 dicembre 2026

La migrazione `20261202195752_optimize_media_policy_and_foreign_keys.sql`
modifica la forma della policy `post_media_add` usando `(select auth.uid())`.
Il ruolo e i controlli su autore del post, proprietario del media e stato
dell’asset restano gli stessi. Aggiunge tre indici per le chiavi esterne di
`post_media` e `poll_votes`, utili durante aggiornamenti e cancellazioni delle
righe padre. [Guida Supabase sulle policy RLS](https://supabase.com/docs/guides/database/postgres/row-level-security#call-functions-with-select).

La suite locale ha superato 270 test, inclusi 68 PGlite. I test verificano che
l’autore possa aggiungere un proprio asset al carosello e che sia respinto
l’uso di un asset altrui o l’inserimento da parte di un altro utente.

## Avvisi di sicurezza

- Per le 58 RPC privilegiate, la verifica cloud precedente ha confermato
  `search_path` vuoto e assenza di EXECUTE per `anon`. Nel sorgente sono stati
  ricontrollati i vincoli di amministratore per ban e moderazione account,
  il filtro sul proprietario per elenco e revoca delle sessioni e la verifica
  dell’amministratore per le istanze federate bloccate. L’accesso da
  `authenticated` richiede ancora la verifica delle autorizzazioni interne
  RPC per RPC. Una revoca generale interromperebbe le chiamate previste.
- Le 17 tabelle con RLS attiva e senza policy non concedono DML diretto né
  ad `anon` né ad `authenticated`. Il rilievo è informativo.
- La protezione contro password compromesse appartiene alle impostazioni
  Supabase Auth. L’attivazione richiede la disponibilità sul piano e una
  decisione sul progetto. [Documentazione Supabase](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).

## Applicazione e ripristino

Migrazione applicata a `sndb` il 2 dicembre 2026 con autorizzazione esplicita.
Il catalogo cloud conferma la policy INSERT per `authenticated` e i tre indici
validi. L’advisor aggiornato non riporta più l’avviso su `post_media_add` né
quelli sulle tre chiavi esterne interessate. Il nome del file segue la versione
`20261202195752` assegnata da Supabase. Il contenuto SQL è identico a quello
verificato in locale.

In caso di rollback, creare una migrazione successiva con il predicato
originale di `post_media_add` e rimuovere soltanto i tre indici aggiunti.
L’originale è in `20261001113000_profile_connections_and_post_media.sql`.
Gli altri indici segnalati come inutilizzati richiedono statistiche
rappresentative del carico prima di considerarne la rimozione.
