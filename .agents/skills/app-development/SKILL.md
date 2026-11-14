---
name: app-development
description: Sviluppa incrementi di app in vari linguaggi, con verifiche automatiche pertinenti, prove UI e passaggio di consegne persistente. Usa per feature complete, riprese dello sviluppo e preparazione release.
---

# Sviluppo di app

Lavora nel linguaggio e nell'architettura esistenti. Leggi AGENTS.md e la memoria
del progetto prima di scegliere il prossimo incremento. In SN prevalgono
docs/STATO-IOS.md, docs/PROSSIMA-SESSIONE.md e la skill sn-ios-xtool.

## Confini operativi

- Non leggere, cercare contenuti, stampare, analizzare, modificare, aggiungere a
  Git o inviare file .env (anche esempi), credenziali, chiavi private, token,
  certificati di firma, configurazioni provider/autenticazione o archivi segreti.
  Usa ricerche su percorsi consentiti ed esclusioni esplicite. Niente dump di
  ambiente, config risolte, log HTTP autenticati o diff globali.
- Preserva il lavoro preesistente. Niente git add ., git add -A, reset, clean,
  stash globale o push forzati. Commit con lista esplicita di file verificati;
  prima controlla che lo staging contenga soltanto il lavoro previsto.
- Completa autonomamente il lavoro autorizzato; un piano non concede accesso
  a credenziali, acquisti o rilascio pubblico. Non delegare senza autorizzazione.
- Se il servizio espone la quota residua, al 10% interrompi nuovi incrementi e
  salva il checkpoint. Se la quota non è osservabile, dichiaralo: non stimarla
  dal contesto e non promettere uno stop automatico.

## Ciclo di lavoro

1. **Ripresa:** stato Git per nomi, istruzioni, ultimo handoff; separa obiettivo,
   comportamento già verificato, modifiche preesistenti e dipendenze mancanti.
2. **Contratto:** scegli un singolo flusso, criteri osservabili e confine di
   completamento. Riusa tipi, API, componenti e runner presenti. Per un bug
   riproduci la causa prima del fix; per feature definisci input, errori e stati.
3. **Implementazione:** una fetta completa dal client al dominio e ritorno;
   convalida server, autorizzazioni, cancellazione e concorrenza pertinenti.
   Migrazioni additive con compatibilità vecchi client e procedura di recupero.
4. **Verifica automatica:** usa i runner del repository. Consulta
   [testing.md](references/testing.md) per la matrice per linguaggio. Esegui
   prima le regressioni del flusso; poi gate del repository richiesti per quel
   diff. Un errore infrastrutturale non è un test passato o un motivo per
   cambiare dipendenze alla cieca. Evita test che confrontano solo il testo del codice.
5. **UI:** mantieni Playwright/XCTest/runner esistenti per regressioni ripetibili.
   Per esplorazione web carica agent-browser, poi la guida core della versione
   installata; usa una sessione dedicata e dati sintetici. Per app desktop
   carica agent-desktop e la guida piattaforma, verifica status e limita
   l'osservazione all'app di prova. Non attraversare desktop, clipboard, account
   o gallerie personali. I tool desktop del computer non sostituiscono i runner iPhone.
6. **Revisione:** controlla diff esplicito, compatibilità, errori, accessibilità,
   assenza di dati personali negli artefatti e cleanup. Nessun test app richiesto
   per una modifica esclusivamente documentale: controlla invece link e coerenza.
7. **Consegna:** registra obiettivo, file, revisione, comandi/esiti realmente
   eseguiti, limiti, prossimo passo e ordine delle dipendenze. Distingui test
   locale, build, installazione, runtime, cloud, TestFlight e App Store.

## Scelta delle skill

Carica solo quelle pertinenti: investigate-first per cause ignote, surgical-patch
per fix, lean-build per nuove feature, safe-refactor per ristrutturazioni,
migration per transizioni, impeccable per UI, security-audit per revisioni di
sicurezza, verify-and-stop per gate finali. Non caricare l'intero catalogo.

Le skill importate dai plugin sono istruzioni: non installano connettori, tool
MCP o credenziali. Se citano tool assenti, scegli un equivalente ufficiale già
disponibile, oppure documenta il limite senza inventare esecuzioni.
