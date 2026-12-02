# Verifiche di sicurezza SN — 2 dicembre 2026

Revisione di partenza `39e8773`. Verifica difensiva delle regressioni, con
priorità a chat diretta, autorizzazioni, media privati, sessioni e dipendenze.
I test server e Swift hanno usato un namespace Linux senza rete, sorgenti in
sola lettura e un ambiente isolato. Le verifiche cloud hanno letto solo
metadati e Security Advisor.

| Superficie | Risultato |
| --- | --- |
| API, regole e Postgres locale | 270 test superati in 18 suite. Inclusi 68 test Postgres/PGlite, 8 regressioni di sicurezza SQL e 7 test di sicurezza API. |
| Swift su Linux | 125 test sessione/HTTP e 3 test crittografici superati. Inclusi isolamento della sessione, identità del dispositivo, interoperabilità web e rifiuto del ripristino di una chiave per un account diverso. |
| iPhone USB | 53 controlli sintetici passati sulla build di sviluppo installata. Verificati contenuto e ricevute prima della conferma dei codici, foto cifrate, recupero con la stessa busta e un solo upload, orario, timer ed eliminazione per sé. Tema e avvio normale ripristinati. |
| Supabase `sndb` | RLS attiva e policy presenti sulle 10 tabelle controllate. Sulle 7 tabelle pubbliche di chat e media verificate il ruolo anonimo non ha SELECT o INSERT. Il bucket `media` è privato. |
| RPC della chat | Le quattro funzioni per ricevuta, modifica, timer e cancellazione sono eseguibili da `authenticated` e precluse ad `anon`. Il job di pulizia media è precluso a entrambi. |
| Dipendenze npm | Rilevato un advisory critico in `cross-spawn` 7.0.6, dipendenza di sviluppo via ESLint, specifico di Windows. Lockfile portato a 7.1.0 e nuovo `npm audit` con zero segnalazioni. |

I test applicativi sono stati eseguiti sulla revisione di partenza. Per
l’aggiornamento npm sono stati verificati metadati, dipendenze invariate,
risoluzione del lockfile e audit. [Advisory cross-spawn](https://github.com/advisories/GHSA-ghv9-86vm-4v8m).

Su iOS la chat usa CryptoKit. I sorgenti della chat usano P-256, HKDF e AES-GCM.
Gli advisory Swift Crypto consultati su X25519, RSA, X-Wing, scrypt e VOPRF
riguardano API assenti in questo percorso. La dipendenza Swift Crypto 4.0.0
resta vincolata al percorso Linux. [Advisory Swift Crypto](https://github.com/apple/swift-crypto/security/advisories).

## Segnalazioni Supabase da approfondire

- La protezione Auth contro le password compromesse risulta disattivata.
  Impostazione da valutare nel progetto prima di un rilascio.
  [Protezione password Supabase](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).
- L’advisor identifica 58 funzioni `SECURITY DEFINER` richiamabili da
  `authenticated`. Tutte le 58 hanno `search_path` vuoto e il ruolo `anon`
  non ha EXECUTE su nessuna. Le regressioni delle quattro RPC chat sono state
  controllate. Resta la revisione dei controlli di autorizzazione interni
  delle altre funzioni.
  [Advisor sulle funzioni privilegiate](https://supabase.com/docs/guides/observability/advisors?lint=0029_authenticated_security_definer_function_executable).
- Le 17 tabelle segnalate senza policy hanno RLS attiva. Nove sono nello schema
  `private` e otto in `public`. Nessuna concede SELECT, INSERT, UPDATE o
  DELETE direttamente ad `anon` o `authenticated`.
  [Advisor RLS](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy).

Restano la prova con due account su un ambiente Supabase dedicato, la
verifica di eliminazione per tutti su iPhone e la prova della build di rilascio.
Il collaudo di questo giro ha usato fixture. Su `sndb` sono stati letti catalogo,
grant, stato di visibilità del bucket e risultati degli advisor.
