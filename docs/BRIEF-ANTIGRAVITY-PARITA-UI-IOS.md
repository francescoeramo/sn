# Brief Antigravity — allineamento visuale web a iOS

**Obiettivo:** aggiornare gradualmente l’interfaccia web di SN affinché condivida
linguaggio visivo, tono e gerarchia con il client SwiftUI iOS attuale. iOS è il
riferimento da conservare. Il web mantiene le proprie funzioni, i pattern adatti a
desktop e le capacità che non esistono ancora nell’app nativa.

Questo è un brief di design e implementazione, non un’autorizzazione a cambiare
prodotto, API, database, autenticazione, privacy o stato delle funzioni.

## Ingresso e fonti autorevoli

Prima di intervenire:

1. Leggere `AGENTS.md`, tutto `docs/MANUALE-PROGETTO.md`, `GEMINI.md`,
   `docs/ANTIGRAVITY.md`, `docs/STATO-IOS.md`, `docs/PROSSIMA-SESSIONE.md` e
   `ios/README.md`.
2. Ispezionare il codice iOS corrente e il web corrente. Per iOS partire da
   `ios/SN/Views/RootView.swift`, `FeedView.swift` e dalle viste del flusso scelto;
   per il web da `app/globals.css`, `components/social-app.tsx`, `post-card.tsx`,
   `primitives.tsx` e dai componenti della stessa funzione.
3. Considerare `docs/STATO-IOS.md` e le prove collegate come stato funzionale;
   i documenti storici M1 sono contesto, non definizione completa della UI attuale.
4. Usare Graphify per domande trasversali sul codice (`graphify query`), e aggiornare
   il grafo dopo modifiche di codice (`graphify update .`).
5. Se si tocca Next.js, leggere prima la guida pertinente in
   `node_modules/next/dist/docs/`, come prescritto da `AGENTS.md`.

`PRODUCT.md` definisce prodotto, pubblico, voce e vincoli. `DESIGN.md` non è al
momento la fonte di un sistema completo. I valori iOS sotto sono estratti dal
sorgente attuale; i valori desktop e le regole responsive sono decisioni di
traduzione da documentare durante il lavoro, non nuovi token attribuiti a iOS.

## Skill da usare

Caricare le skill solo quando disponibili nell’ambiente Antigravity; il fatto che
siano indicate qui non implica che siano installate.

- **`app-development`** — workflow locale `.agents/skills/app-development/SKILL.md`;
  usare per ripresa, implementazione per fette verticali, verifiche e handoff.
- **`impeccable`** — skill disponibile nel profilo Codex in
  `/home/fra/.agents/skills/impeccable/SKILL.md`; in Antigravity cercare la copia
  effettivamente disponibile. Modalità **Operate** per l’app autenticata, **Read**
  per viste informative. Prima di un intervento usare `impeccable context` e
  consultare il progetto reale. Comandi utili: `critique` prima della fetta,
  `extract` per consolidare token/componenti dopo aver capito il sistema,
  `polish` al termine. Non generare una nuova identità che contraddica iOS.
- **`web-design-guidelines`** — skill Codex disponibile in
  `/home/fra/.codex/skills/web-design-guidelines/SKILL.md`; se presente, usarla
  per accessibilità, semantica e comportamento responsive del web.
- **`vercel-react-best-practices`** — skill Codex disponibile in
  `/home/fra/.codex/skills/vercel-react-best-practices/SKILL.md`; se presente,
  consultarla per le modifiche React/Next non banali.
- **`writing-for-agents`** — skill Codex in
  `/home/fra/.codex/skills/writing-for-agents/SKILL.md`; usata per mantenere questo
  brief consultabile e collegato agli ingressi agent.

Le ultime due skill web e React sono raccomandazioni per la futura implementazione,
non skill già eseguite da questo documento. `sn-ios-xtool` serve soltanto se il
lavoro modifica o verifica il client nativo: il mandato ordinario qui è il web.

## Direzione visiva da iOS

### Colore

In `ios/SN/Views/RootView.swift`, `SNAppearance` definisce il fondo carta e
l’accento adattivi al tema. I valori RGB sorgente sono:

| Ruolo | Chiaro | Scuro | Uso |
| --- | --- | --- | --- |
| Carta (`paper`) | `0.99, 0.97, 0.93` ≈ `#FDF8ED` | `0.12, 0.10, 0.09` ≈ `#1F1A17` | fondo principale e barre |
| Terracotta (`accent`) | `0.56, 0.25, 0.17` ≈ `#8F402B` | `0.96, 0.69, 0.55` ≈ `#F5B08C` | tint e azioni principali |
| Testo e stati | ruoli semantici SwiftUI (`primary`, `secondary`, `red`) | ruoli semantici SwiftUI | testo, metadati, errori |

Gli esadecimali sono conversioni indicative dei valori RGB del sorgente; se una
conversione esatta differisce per arrotondamento, prevale il valore RGB iOS.
Il web deve offrire tema chiaro e scuro, mantenere la preferenza di tema esistente
e rispettare `prefers-color-scheme` quando la scelta è “sistema”. Definire token
semantici CSS (carta, superficie, testo, testo secondario, separatore, accento,
errore, stato positivo) e mappare i componenti a questi ruoli.

Il violetto attuale del web (`--violet`, `--lilac`) non è il colore d’identità da
portare avanti per l’interfaccia SN: sostituirlo con la terracotta per i ruoli di
brand/azione. Colori funzionali necessari a sondaggi, stati, grafici o contenuti
di terze parti possono restare distinti, con contrasto sufficiente e senza
diventare accenti decorativi concorrenti. Non ricolorare loghi esterni.

### Tipografia

- Il marchio/titolo “SN” nel Feed nativo usa `.system(.title2, design: .serif)` e
  peso bold. Sul web usare una serif di sistema o un asset locale già presente;
  non caricare font da servizi esterni.
- Corpo, controlli, moduli e metadati nativi usano gli stili di sistema SwiftUI e
  Dynamic Type. Sul web mantenere il sans leggibile già locale e la gerarchia
  esistente; non imporre il serif al corpo.
- Conservare il tono italiano sobrio, diretto e accogliente definito in
  `PRODUCT.md`. Non introdurre copy da dashboard/SaaS, gamification o urgenza.
- Evitare dimensioni fisse che impediscano zoom, reflow o ingrandimento testo.

### Superfici, forme e densità

- Il Feed SwiftUI usa una `List` semplice `.plain`, fondo carta, righe con inset
  di 20 pt e spaziatura verticale dei contenuti di 12 pt. Le separazioni sono
  leggere; la gerarchia deriva da tipografia, spazio e componenti di sistema.
- Conservare sul web una superficie piana e calma: meno pannelli annidati,
  ombre decorative e card con grandi raggi. Usare separatori e superfici sobrie;
  riservare una superficie distinta ai contenuti che ne hanno bisogno.
- Mantenere avatar, media, avvisi contenuto, post, sondaggi, chat e dialoghi come
  componenti comprensibili e coerenti. I media devono restare protagonisti senza
  cornici ornamentali aggiunte.
- Non imitare sul web la `List`, le barre o le sheet iOS in modo letterale:
  adottare affordance web accessibili e responsive che esprimano la stessa
  gerarchia e gli stessi stati.

### Navigazione e icone

- iOS usa tab Feed/Profilo, stack separati e controlli nativi con SF Symbols,
  label/accessibility label e tint terracotta. L’aspetto esatto varia con iOS.
- Il web mantiene navigazione desktop e mobile proprie. Riordinare visivamente
  priorità e stati per avvicinarli a iOS, preservando destinazioni e capacità
  web già esistenti. Evitare di nascondere funzioni solo perché non hanno un
  corrispettivo nativo.
- Mantenere le icone coerenti, accompagnate da testo o nome accessibile, senza
  emoji usate come icone di controllo. Non rendere i contatori pubblici dei like
  il fulcro dell’interfaccia.

## Contratto di prodotto che la UI deve rispettare

- SN è un social italiano centrato sulle relazioni, sulla condivisione intenzionale
  e sul rispetto del tempo. Il feed è cronologico e finito: caricamento deliberato
  dei post precedenti e indicazione di fine; niente scroll infinito o ranking
  d’ingaggio.
- Privacy, visibilità, blocchi, scadenze e consensi devono essere comprensibili.
  Nessun tracker/advertising, contatore pubblico enfatizzato o badge rossi
  pervasivi. Non aggiungere promesse di sicurezza non dimostrate.
- Conservare stati distinti per caricamento, vuoto, offline, errore recuperabile,
  errore non recuperabile, invio in corso, esito ambiguo e successo. Non mascherare
  l’errore di rete come feed vuoto.
- Tenere le conferme e gli errori vicino all’azione che li ha generati. Le azioni
  distruttive restano esplicite; i moduli spiegano visibilità e conseguenze.
- Il brief prodotto e lo stato d’implementazione non sono la stessa cosa. Non
  presentare una funzione pianificata o un gate aperto come già disponibile.

## Ambito web e mappa della traduzione

La parità richiesta è visiva e di gerarchia; non implica parità funzionale completa
tra web e iOS. Conservare il web più ampio (per esempio moderazione, note della
comunità, eventi, digest e federazione quando implementati) e rappresentare tali
sezioni con gli stessi token, tipografia, spaziatura e tono.

Ordine consigliato per fette verticali, con una route e i relativi stati per volta:

1. **Fondamenta:** token chiaro/scuro, focus, superfici, tipografia, pulsanti,
   link, campi, separatori, avatar e icone. Controllare che il tema scelto
   sopravviva a ricarica e navigazione.
2. **Feed e post:** intestazione, storie, righe post, autore, data, testo, media,
   avviso contenuto, azioni, commenti, paginazione/fine feed, vuoto/offline/errore.
3. **Profilo e relazioni:** identità, archivio, follow/richieste, blocchi, salvati,
   notifiche e impostazioni; mantenere chiari privacy e accessibilità.
4. **Composizione e contenuti:** composer post/storia, ricerca, sondaggi, album e
   collaborazione, con limiti, selezione media, caricamento, annullamento ed esiti.
5. **Conversazioni:** elenco, chat diretta e di gruppo, verifiche, cifratura,
   ricevute, media, scadenze e stati offline. La UI non deve suggerire capacità
   E2EE diverse da quelle implementate.
6. **Superfici solo web:** autenticazione/inviti, moderazione, note, eventi,
   digest, pannelli amministrativi e funzioni federate: stessi fondamenti visivi,
   pattern web appropriati e feature flag/accessi già esistenti.

Per ogni fetta: tracciare il percorso e i componenti condivisi, fare una sola
modifica coerente, controllare che le interazioni non siano cambiate per errore,
poi aggiornare questa mappa o lo stato solo se cambia l’avanzamento reale.

## Responsive e accessibilità

- Il mobile web deve richiamare la gerarchia iOS, occupare bene l’area utile e
  rispettare safe-area e tastiera virtuale. Desktop conserva navigazione e larghezze
  di lettura adeguate, senza allargare eccessivamente il feed.
- Testare almeno 320, 390/430, 768, 1024 e 1440 px, in tema chiaro e scuro. Verificare
  menu, dialoghi, composer, media larghi e contenuto lungo.
- Reflow senza scroll orizzontale, zoom fino al 200%, focus visibile, ordine tastiera
  logico, label per controlli icon-only e nomi/ruoli/stati semanticamente esposti.
- Contrasto WCAG AA come soglia di progetto per testo e controlli; non affidarsi
  al colore solo per esprimere stato. Le aree di attivazione touch devono essere
  comode e separate.
- `prefers-reduced-motion` riduce o elimina animazioni non essenziali. Ogni media
  ha testo alternativo utile; descrizioni sensibili non devono esporre contenuto
  nascosto prima dell’azione “Mostra”.

## Vincoli tecnici e sicurezza del lavoro

- Stack esistente Next.js, React, TypeScript, CSS/Tailwind e componenti locali.
  Riutilizzare i componenti correnti prima di introdurre dipendenze o un nuovo
  design system. Centralizzare token invece di aggiungere override casuali in fondo
  a `app/globals.css`.
- Preservare semantica, navigazione, query, autorizzazioni, RLS, sessione, API,
  localizzazione e stati di caricamento. Una modifica visiva non deve aggirare i
  controlli di accesso o alterare una scrittura.
- Non aprire, cercare, stampare, diffare, modificare o versionare `.env`, segreti,
  credenziali, chiavi/token, certificati o configurazioni provider/auth. Vietato
  staging indiscriminato. Preservare ogni modifica locale preesistente.
- Non avviare deploy, migrazioni o operazioni cloud come parte del restyling.
- Seguire le convenzioni di test esistenti e la verifica richiesta da `AGENTS.md`;
  distinguere test automatizzati, review visuale locale e prova cloud/device.

## Criteri di completamento per ogni fetta

- La schermata mostra la stessa gerarchia visiva di iOS: carta calda, accento
  terracotta, tipografia e stati coerenti, superfici sobrie. Confrontare con
  iOS corrente o con catture aggiornate, non solo con questo testo.
- Tutte le funzioni preesistenti di quella route continuano a essere raggiungibili;
  ogni stato di caricamento, vuoto, errore, successo e contenuto lungo è verificato.
- Tema chiaro/scuro e viewport indicati sopra sono controllati; nessun overflow,
  sovrapposizione, testo tagliato o controllo senza label/focus.
- Le verifiche di codice pertinenti passano. Elencare i comandi e gli esiti, senza
  descrivere la sola build come prova runtime o cloud.
- Un reviewer può confrontare screenshot prima/dopo e vedere quali componenti
  sono stati allineati. Aggiornare documentazione/handoff con percorso, file,
  risultati, limiti e prossima fetta.

## Primo incarico ad Antigravity

Iniziare con una ricognizione read-only del Feed web e iOS: mappare componenti,
stati e scarti visivi; acquisire screenshot locali in tema chiaro/scuro e mobile/
desktop se il runner disponibile lo consente. Proporre la prima fetta concreta
senza toccare codice. Dopo l’approvazione del proprietario, implementare solo le
fondamenta visuali e il Feed, poi mostrare le verifiche e un confronto prima/dopo.
Non estendere il restyling alle altre route finché questa fetta non è stata
verificata.

## Skill e strumenti usati per questo brief

- `app-development`: letti i workflow e i limiti del progetto.
- `writing-for-agents`: letto per costruire un brief con fonte di verità,
  disclosure e criteri osservabili.
- `impeccable`: letto il flusso, eseguito `impeccable context` e ispezionati
  `PRODUCT.md`, il codice web e il sorgente iOS. Nessun comando di build/edit UI
  eseguito; la skill è stata usata per la preparazione del brief.
- Graphify: eseguite due query per localizzare i nodi UI web e SwiftUI.

Nessun test applicativo o screenshot di runtime è stato prodotto in questa sessione.
