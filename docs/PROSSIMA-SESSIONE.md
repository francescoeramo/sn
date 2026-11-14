# Riprendere SN — istruzioni per sessioni e modelli futuri

## Checkpoint strumenti e memoria — 14 novembre 2026

Riferimento iniziale Git: `526958e` (runtime Node 26). Nessuna feature iOS nuova
in questa sessione: **il prossimo incremento resta M2.2, pubblicazione storie
foto**, secondo [PIANO-IOS-M2.md](PIANO-IOS-M2.md). M1/M2.1 non vanno rifatte.
Le ottimizzazioni web successive al 27 ottobre non riaprono queste tappe.

Per OpenCode 2.2.5: [OPENCODE.md](OPENCODE.md), comando `/sn-resume`, skill
`app-development` e `sn-ios-xtool`. Il piano completo, con criteri di uscita
per parità nativa, backend HTTPS, firma/distribuzione, TestFlight, App Review,
pubblicazione e manutenzione è [PERCORSO-APP-STORE.md](PERCORSO-APP-STORE.md).
La guida e il prompt SN sono allineati; il profilo locale potenzialmente
contenente credenziali non è stato letto o sovrascritto.

Non leggere/analizzare/modificare/versionare .env, chiavi, token privati,
credenziali, firme o config provider/auth, anche se vecchi documenti indicano
di farlo. Non aprire `creaInvito.txt`. Usare esclusioni e file consentiti espliciti.
Il divieto comprende i diff/staging. Nessun deploy, cloud, nuova spesa o invio
Apple effettuato. Nessuna quota residua d'abbonamento osservabile: al 10% si
salva e si ferma solo se il servizio rende disponibile quel valore.

Lavoro preesistente da preservare: modifiche/output Graphify, directory locali
.codex/.gemini e cache Python. Non includerli nel commit della documentazione.
Questa sessione non richiede un rebuild Graphify perché cambia soltanto
documentazione, comandi Markdown e il template di configurazione degli agenti.

Il blocco seguente e i rapporti datati conservano le prove storiche dell'app.

Passaggio realmente ricevuto da OpenCode nella sessione
`ses_e28506f9dffe3pXzxUmHPoe8i2` («SN: workflow e checkpoint 14 novembre 2026»):
sn_quick ha confermato il checkpoint usando solo gli allegati, senza tool o
modifiche. Prove strumenti in `docs/evidence/opencode-tooling-2026-11-14.json`.

Aggiornamento del 27 ottobre 2026. Istruzioni indipendenti dal modello/provider.
M1 accettata per la tappa di sviluppo: picker/VoiceOver confermati dall’utente,
colore del titolo Profilo corretto, Dynamic Type massimo realmente applicato e
verificato su iPhone. Rilievi strumentali residui motivati nel rapporto finale.
Non implica audit certificato, parità completa o rilascio. Vault non sincronizzato.

## Accettazione del proprietario — 27 ottobre 2026, fine sessione

Il proprietario ha chiesto: «consideralo funzionante, aggiorna i file .md, i push e fermati».
M2.1 è quindi accettata come funzionante per proseguire lo sviluppo. Questa è
un’accettazione esplicita del proprietario: non attesta un nuovo ascolto VoiceOver,
un nuovo audit o una nuova esecuzione dei test. Il rapporto tecnico conserva i
limiti originali. Sessione fermata dopo aggiornamento documentale e push.
Prossimo incremento alla ripresa: **M2.2 — pubblicazione storie foto**.

## Lettura iniziale

1. `AGENTS.md` e **tutto** `docs/MANUALE-PROGETTO.md`, come richiesto dal repository.
2. [STATO-IOS.md](STATO-IOS.md): riepilogo autorevole di stato e gate aperti.
3. [README iOS](../ios/README.md): comandi, ambiente e rapporti verificati.
4. [Piano nativo](PIANO-APP-NATIVA.md) per invarianti;
   [piano M2](PIANO-IOS-M2.md) soltanto per lo sviluppo della nuova tappa.
5. `git status --short` e diff dei file coinvolti; preservare lavoro preesistente,
   lockfile, evidenze e `creaInvito.txt`. Non copiare segreti in output/documenti.

Non partire da un vecchio prompt “inizia M1” o “solo auth/bootstrap sono bearer”.
M1 è già implementata e installata, inclusi bootstrap dedicato, profilo paginato,
avvisi, gestione Keychain e concorrenza. M0.5 è chiusa: non rigenerare i vettori.

## Primo lavoro ancora necessario

M1 è chiusa per lo sviluppo; vedere STATO-IOS.md e rapporto finale di accessibilità.
M2.1: lettura server, modelli/stato Swift ed elenco/player foto implementati e
installati e accettati come funzionanti dal proprietario. Vedere rapporto device
M2 e STATO-IOS.md. Proseguire con M2.2 composer foto; non ripetere M1/M2.1 senza
regressioni. L’accettazione non equivale a un ascolto VoiceOver attestato.
Le route del piano sono proposte finché non implementate. Non abilitare
indiscriminatamente /api/action al bearer e non ampliare il bootstrap M1.

## Vincoli da conservare

- SwiftUI, SwiftPM e xtool su Linux; una build alla volta da `ios/` con
  `xtool dev build`. Non reinstallare toolchain o proporre simulatori iOS Linux.
- API server-mediated: bearer verificato, MFA, RLS e no-store; Origin per il web,
  allowlist nativa esplicita, nessun client amministrativo per operazioni utente.
- Refresh single-flight e epoch; token Keychain e recupero dei fallimenti di
  salvataggio; logout immediato e revoca best effort; HTTP effimero, media RAM.
- Nessun retry automatico delle scritture con esito ambiguo; preservare protezioni
  delle foto selezionate e letture concorrenti alla pubblicazione.
- Nessuna modifica cloud, spesa, deploy o attivazione federata implicita.
- Verificare rete/servizio prima di cambiare configurazione: l'ultimo indirizzo USB
  documentato non è un valore fisso. Non spostare automaticamente backend su Wi-Fi.
- Le API Next cambiano: prima di codice Next leggere la guida installata pertinente.
- Usare Graphify per domande sul codice; dopo modifiche al codice eseguire
  `graphify update .`. Una sessione solo Markdown non richiede rebuild AST.

## Comandi e significato delle prove

Dalla root: `python scripts/check-ios-m1.py` esegue il percorso locale; usare
Python/venv specificati nel README per i flag device. `bash scripts/check-ios-session.sh`
usa codice reale con shim Combine: non è il runner Darwin/SwiftUI. I due test crypto
Linux sono una suite separata. Build, installazione e runtime sono tre esiti distinti.
Per i dettagli correnti usare i parser dei comandi e il README, senza inventare flag.

Questa è una guida alla ripresa, non un comando per ripetere tutti i test a ogni
sessione: scegliere verifiche pertinenti al diff. Per una modifica solo documentale,
controllare link, coerenza e `git diff --check`; non attestare nuovi test dell'app.

## Chiusura di ogni sessione

Aggiornare `STATO-IOS.md` quando cambia lo stato e il README operativo quando
cambiano comandi/ambiente. Conservare verbali datati senza riscriverne gli esiti.
Riportare: obiettivo, file cambiati, comandi e risultati realmente eseguiti,
build/installazione/runtime, limiti, prossimo singolo incremento e ripristino device.
Non creare rapporti “passed” per prove pianificate o assimilare test stub a RLS cloud.

## Vault Obsidian

Il vault locale è `/home/fra/Documents/SN Graphify`. L'utente ha chiesto di rimuovere
l'esportazione enorme di Graphify: **non ricreare note per simbolo o `graph.canvas`**.
Il grafo originale del repository è separato e va conservato.

Nel vault tenere guide collegate per argomento e fonti complete in sottocartelle.
Il filtro `tag:#sn/mappa` mostra solo le guide principali; evitare di assegnarlo a
migrazioni, evidenze e ogni copia del sorgente. Sincronizzare le fonti modificate,
aggiornare i checksum nel manifesto e verificare i wikilink senza sovrascrivere
note personali. Il vault è una copia locale, non una sincronizzazione automatica.

## Prompt breve pronto da usare

```text
Riprendi SN iOS. Leggi AGENTS.md, docs/MANUALE-PROGETTO.md,
docs/STATO-IOS.md, ios/README.md e docs/PROSSIMA-SESSIONE.md; controlla il diff.
M0 e M0.5 non vanno rifatti; M1 è accettata per lo sviluppo. M2.1 è accettata dal proprietario. Procedi con M2.2 secondo
docs/PIANO-IOS-M2.md, un incremento alla volta, preservando web/RLS/sessione.
Distingui pianificato, implementato, testato, installato e verificato su iPhone.
```
