# SN con Antigravity

## Ripresa del progetto

Aprire `/home/fra/Projects/sn` come workspace. L’ingresso condiviso è
[GEMINI.md](../GEMINI.md), collegato ad [AGENTS.md](../AGENTS.md), al manuale
e allo [stato iOS](STATO-IOS.md). Le skill del progetto sono in `.agents/skills/`:
`app-development` per il ciclo completo e `sn-ios-xtool` per iOS Linux/device.
Non serve copiare il catalogo personale o modificare impostazioni/provider.

La documentazione ufficiale riconosce [GEMINI.md e AGENTS.md come regole workspace](https://antigravity.google/docs/rules/)
e la [scoperta delle personalizzazioni](https://antigravity.google/docs/customization-discovery/).
I file sono aggiornati; il caricamento effettivo nell’app Antigravity non è stato
collaudato in questa sessione. I comandi `.opencode/commands/` appartengono a
OpenCode: in Antigravity leggere GEMINI.md e richiamare le skill disponibili.


Il checkpoint del 3 dicembre 2026 aggiunge notifiche interne, preferenza sulle menzioni e risposte ai commenti. Il collaudo dei viewer M2 con più account Supabase resta aperto.
[Stato e verifiche](STATO-IOS.md).

## Prompt pronto

```text
Riprendi SN. Leggi GEMINI.md, AGENTS.md, tutto docs/MANUALE-PROGETTO.md,
docs/STATO-IOS.md, docs/PROSSIMA-SESSIONE.md e ios/README.md.
Riprendi da M3.4, notifiche interne e preferenza sulle menzioni.
Verifica notifiche e risposte ai commenti su iPhone. Segui i residui M3
in docs/STATO-IOS.md.
Per la matrice viewer M2 consulta docs/IOS-M2-VERIFICA.md.
Distingui test Linux, build Darwin, installazione, fixture e conferme reali.
Restano prove cloud multi-account; preserva il lavoro
locale e il divieto di accesso a credenziali/configurazioni provider/auth.
```

Comandi xtool e ripristino dell’accesso Apple sono nel README iOS; l’accesso con
credenziali/codice Apple resta locale al proprietario. La quota residua non è
osservabile. Nessun deploy, intervento cloud o spesa implicito nella ripresa.
