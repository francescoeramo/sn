# Relazioni native — 26 novembre 2026

## Contratto

Dal profilo visitato: seguire un pubblico o chiedere accesso a un privato,
annullare/smettere di seguire, accettare/rifiutare una richiesta in ingresso,
bloccare e sbloccare il profilo già aperto. Dal proprio profilo: elenco delle
richieste ricevute e navigazione al richiedente. Operazioni esplicite, nessun
toggle, nessun reinvio automatico delle scritture. Gestione globale dei blocchi,
ricerca e nuove interazioni sui post restano incrementi successivi.

## Server e dominio

Modulo native-relationships.ts: GET relationship restituisce soltanto le due
direzioni del rapporto con il target. Il blocco proprio resta leggibile anche
quando RLS nasconde il profilo, permettendo lo sblocco nel dettaglio. Un profilo
altrimenti invisibile restituisce 404, senza rivelare chi abbia bloccato chi.
POST accetta soltanto target_id e sei azioni, impedisce auto-relazioni e usa
l’identità verificata del chiamante. Insert con ON CONFLICT DO NOTHING per
follow/blocco; trigger e policy esistenti applicano privacy, rate limit e revoca.
Accetta/rifiuta solo richieste pendenti dirette al chiamante; unfollow solo dal
chiamante al target; unblock solo del blocco proprio. Nessun client admin.

GET requests: incoming pending del chiamante, join interno ai soli profili
visibili, pagine 40+1 per follower UUID. Nessuna colonna temporale inventata.
Bearer richiesto prima dell’identità, MFA/RLS/no-store; Origin web preservato,
nessuna abilitazione generica di /api/action. Nessuna nuova migrazione o cloud.

## Client

RelationshipState separa lettura, scrittura e riconciliazione. Un esito perso
blocca nuove modifiche fino a una lettura riuscita. Lock locale e nel coordinatore,
revisioni e epoch impediscono doppi invii o applicazione dopo logout/background.
Controlli nativi con conferma per blocco/unfollow, minimo 44 pt e testo dinamico.
Richieste finite, vuoto/errore/retry, navigazione a valori tipizzati e percorso
stabile quando le mutazioni rimuovono i dati della lista precedente.

Revoca/unfollow invalidano feed, storie, cache e download RAM; una lista di diniego
locale impedisce anche ai refresh avviati mentre la scrittura è pendente di
ripristinare i contenuti. Diniego sciolto solo dopo completamento o rilettura
coerente. Le pagine del profilo catturano anche la generazione del contenuto.
Due test hanno riprodotto il ripristino del vecchio feed durante un blocco e
la consegna di una pagina privata iniziata prima del blocco; verdi dopo il fix.
Non è una revoca push: i cambiamenti effettuati altrove richiedono nuova lettura.

## Verifiche locali

- npm run typecheck e npm run lint: passati.
- npm test: 237 test in 16 file, zero errori.
- Test mirati native-relationships/native-social/database: 119 passati.
- PGlite: ownership, richiesta privata, accettazione, nessuna duplicazione di
  follow/blocchi, rifiuto che non cancella un follow già accettato, blocco che
  interrompe entrambi i follow e toglie profilo/post, sblocco senza ripristino.
- bash scripts/check-ios-session.sh: 103 XCTest Linux, zero errori. HTTP reale
  con trasporto .invalid e shim Combine, non UI/Keychain/Darwin.
- xtool dev build: build Darwin riuscita con toolchain esistente.
- npm run build: primo tentativo fermato dall’avviso sicurezza dipendenze;
  ripetizione riuscita senza aggiornare dipendenze. Avviso da valutare separatamente.

## Verifica dispositivo e limiti

Runner esteso scripts/check-ios-person.py --relationships, solo fixture .invalid;
OCR/HID dopo marker e nessuna navigazione AX o galleria. Le operazioni restano
locali al trasporto sintetico: nessuna notifica/follow inviata a persone reali.
Run finale: **62 controlli UI passati** per pubblico/privato, accettazione,
annullamento, rifiuto senza richiesta fantasma, blocco/sblocco, Dynamic Type
massimo in entrambi i temi ed esito perso con una sola scrittura e riconciliazione.
Tema, testo e avvio normale ripristinati. Screenshot in
.impeccable/review/relationships/, esclusi da Git; esiti nel JSON omonimo. I tentativi falliti non sono contati come prove passate.
L’iniziale navigazione dalla lista richieste non proseguiva al dettaglio:
resa esplicita e tipizzata la destinazione nel percorso del tab Profilo.

L’installer finale ha completato il trasferimento ma non ha emesso Verifying:
dopo attese senza progresso è stato interrotto con SIGINT. Ha stampato successo
ed exit 0, che non sono stati equiparati alla verifica mancante. La nuova build
è stata poi avviata e riconosciuta dal nuovo percorso tipizzato; avvio fixture
inizialmente fallito con CoreDevice 10002, seguito da avvio normale riuscito.
Il driver ritenta una sola volta questo avvio locale, mai le mutazioni HTTP.

Restano prove reali multi-account e ascolto VoiceOver dei nuovi controlli.
La conferma del proprietario riguarda il precedente incremento e non è stata
estesa automaticamente. Elenco globale dei blocchi ancora da implementare:
lo sblocco attuale è nel dettaglio mantenuto aperto dopo il blocco. Il database
nasconde i metadati dei profili bloccati; non si aggira RLS per mostrarne i nomi.
Quota residua non osservabile; nessun deploy o cambiamento cloud.

## Revisione e regressione finali

Regressione UI del profilo di sola lettura: **45 controlli passati**, incluso
ritorno al feed, paginazione e fine, vuoto/404, chiaro/scuro e massimo testo.
Anche questo run ha ripristinato tema, dimensione testo e avvio normale.

Revisione Impeccable separata: primo avvio fermato dal limite d’uso del servizio;
ripetizione riuscita, **ship** per le nove catture e i sorgenti dell’estensione,
nessuna correzione materiale richiesta. Confronto documenter: sistema nativo
esistente preservato, nessun file DESIGN o sidecar aggiunto. Questi giudizi
non sono prove di VoiceOver, autorizzazioni cloud o verifica installer.

Graphify aggiornato; modifiche/cache preesistenti conservate fuori dal checkpoint
applicativo. Diff esplicito e link documentali verificati, nessun file privato
in staging. Prossimo incremento: completare il contratto della gestione globale
dei blocchi rispettando RLS, poi dettaglio post/commenti M3.2. Non rimuovere le
protezioni sulle scritture ambigue né ripetere M0.5 senza regressione.
