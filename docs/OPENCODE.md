# SN con OpenCode

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 26 novembre 2026:** profili e relazioni implementati;
> compositore avanzato con carousel, sondaggi e apertura collaborazioni/inviti.
> [Stato e prossimo passo](STATO-IOS.md) · [Contratto e prove della pubblicazione](evidence/ios-advanced-publishing-2026-11-26.md).
> M2 player e VoiceOver precedenti confermati; prove cloud multi-account aperte.
> I verbali datati precedenti restano storici; prevale lo stato corrente.
<!-- sn-ios-context:end -->

Aggiornamento operativo del **14 novembre 2026**, OpenCode **2.2.5** verificato
con il CLI. Provider, credenziali e configurazioni di autenticazione esistenti
non sono stati aperti o modificati. Nessun cambio di modello imposto.

## Ripresa

```bash
cd /home/fra/Projects/sn
opencode
```

Usa `/sn-resume` dal checkpoint corrente: profili/relazioni e pubblicazione
avanzata implementati. Leggi [stato](STATO-IOS.md), [ripresa](PROSSIMA-SESSIONE.md)
e il manuale richiesto da AGENTS.md; prove e limiti nel
[verbale](evidence/ios-advanced-publishing-2026-11-26.md).
Per Antigravity: [guida](ANTIGRAVITY.md).

Il percorso completo fino a rilascio, manutenzione e aggiornamenti è
[PERCORSO-APP-STORE.md](PERCORSO-APP-STORE.md). `/sn-release-plan` controlla
la prossima dipendenza incompleta senza avviare deploy o submission.

## Comandi e workflow

| Comando | Scopo |
| --- | --- |
| `/app-dev <richiesta>` | Un incremento completo nello stack esistente con prove e checkpoint |
| `/app-verify <ambito>` | Gate automatici pertinenti, senza nuove feature |
| `/app-handoff` | Salva stato verificato, limiti e prossimo passo |
| `/sn-resume <richiesta>` | Ripresa SN dal checkpoint corrente e skill xtool |
| `/sn-release-plan` | Dipendenze fino a TestFlight/App Store e manutenzione |

I primi tre sono globali in `~/.config/opencode/commands/`; tutti e cinque
sono anche versionati in `.opencode/commands/` per riprodurre il workflow SN.
La skill `app-development` è globale e ha una copia locale versionata in
`.agents/skills/app-development/`, con una matrice test per JS/TS, Python, Swift, Kotlin/Java,
Flutter, Go, Rust, .NET, C/C++ e SQL. Usa i runner già presenti, carica le
skill solo quando pertinenti e distingue build, installazione e runtime.

L'agente SN usa il prompt versionato [sn-ios.md](agents/sn-ios.md), aggiornato
al checkpoint. Il template pubblico [opencode.sn.json](agents/opencode.sn.json)
resta un riferimento storico non riletto in questa sessione; il file attivo `opencode.json` non è stato letto o riscritto perché
potrebbe contenere credenziali. Vecchi comandi `/sn-ios` o `/sn-status` definiti
nel profilo attivo possono quindi conservare un testo storico: usare i nuovi
comandi e la memoria corrente. Non ripristinare il template sopra il profilo
locale: si perderebbero eventuali personalizzazioni.

## Skill installate e integrazione

Skill ufficiali scaricate dai repository Vercel Labs:

- agent-browser;
- agent-desktop e guide linux, macos, windows, ffi;
- react-best-practices, composition-patterns, web-design-guidelines.

Le skill locali, quelle di sistema e quelle dei plugin presenti sono esposte
in `~/.config/opencode/skills/`, con namespace per i plugin per evitare
collisioni. L'inventario locale è `~/.config/opencode/skills-inventory.json`.
Non viene committata nel progetto una copia dell'intero catalogo personale.
La skill SN `sn-ios-xtool` rimane in `.agents/skills/`, percorso supportato
nativamente da OpenCode; Graphify resta nella directory locale preesistente.

Per ripetere il collegamento dopo nuove installazioni:

```bash
python /home/fra/.config/opencode/scripts/sync-skills.py
opencode reload
```

Lo script usa soltanto percorsi delle skill, non legge config utente o segreti,
non sovrascrive destinazioni in conflitto e mantiene i riferimenti a script,
asset e documentazione delle skill. I collegamenti alla cache dei plugin sono
locali e possono richiedere un aggiornamento dopo rimozione/cambio versione
del plugin. L'inventario segnala conflitti, non li risolve cancellando file.

Una skill importata **non installa il relativo tool MCP o connettore**. Le
istruzioni per app, pet o documenti richiedono le capacità del rispettivo
runtime. In OpenCode controllare i tool effettivi e dichiarare le dipendenze
mancanti. Non fingere esecuzioni né copiare le credenziali di Codex.

## Automazione browser e desktop

CLI globali installati in `/home/fra/.local/bin/`:

- agent-browser 0.43.0;
- agent-desktop 1.3.1.

Prima dell'uso: caricare agent-browser e `agent-browser skills get core`, oppure
agent-desktop con `agent-desktop status` e la guida della piattaforma.
Le guide servite dai CLI corrispondono alle versioni installate.
Usare browser con sessione dedicata, fixture e profilo isolato. Le regressioni
web restano in Playwright: l'automazione esplorativa non le sostituisce.
Agent-desktop ha rilevato Linux e accessibilità granted; questo non dimostra
il controllo di ogni app, né il supporto iPhone, né una prova grafica completa.

## Verifica del passaggio di consegne

OpenCode ha ricevuto i tre documenti di checkpoint nella sessione
`ses_e28506f9dffe3pXzxUmHPoe8i2`, titolo
«SN: workflow e checkpoint 14 novembre 2026». L'agente sn_quick ha confermato
M2.2, comandi e percorso App Store, senza eseguire tool o modifiche.
L'API del runtime SN conferma M2.2 e il divieto di file privati nel prompt sn_ios.
La discovery comandi del progetto include i cinque nuovi comandi; quella skill
conferma agent-browser, agent-desktop, guida Linux e app-development.
La risposta completa del catalogo supera il limite di output del CLI: il
conteggio di 114 importazioni deriva dall'inventario locale verificato, tutte
con SKILL.md raggiungibile, non da una risposta API completa non disponibile.

Il CLI browser è stato provato su una pagina data: sintetica, con Chromium
locale: lettura pulsante 0, click semantico, nuova lettura pulsante 1 e chiusura
della sola sessione di prova. Nessun account o dato SN coinvolto.
Chromium di sistema ha segnalato una patch più recente: non è stato aggiornato
come effetto collaterale dell'installazione delle skill.

Per iPhone seguire `ios/README.md` e i runner esistenti. Niente scansioni AX della
galleria o di superfici personali. Non usare istruzioni generiche desktop per
aggirare questi vincoli.

## Protezione file e consumo

Per questa attività e le riprese correlate non leggere, analizzare, modificare,
committare o inviare .env, esempi .env, file con chiavi/token privati, credenziali,
firme o configurazioni provider/auth. Evitare ricerche globali dei contenuti,
dump ambientali, log autenticati, git add . e diff indiscriminati. Lo sviluppo
può continuare sui sorgenti e fixture consentiti senza aprire questi file.

Al 10% di quota residua, **se esposta dal servizio**, salvare il checkpoint e
fermarsi. Il CLI non fornisce qui la quota residua dell'abbonamento Codex:
statistiche di token o costo non equivalgono a quella percentuale. Non promettere
uno stop automatico basato su un dato non osservabile.

## Fonti

- [Vercel Labs agent-browser](https://github.com/vercel-labs/agent-browser)
- [Vercel Labs agent-desktop](https://github.com/vercel-labs/agent-desktop)
- [Vercel Labs agent-skills](https://github.com/vercel-labs/agent-skills)
- [OpenCode: skill e discovery](https://opencode.ai/docs/skills/)
- [OpenCode: comandi](https://opencode.ai/docs/commands/)
- [xtool ufficiale](https://github.com/xtool-org/xtool)
