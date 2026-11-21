# M2 — conferme del proprietario, 21 novembre 2026

Il proprietario ha prima confermato pubblicazione e visione di una storia foto,
dopo avere ripristinato Supabase sospeso per inattività. Successivamente ha
segnalato l'impossibilità di preparare i video, chiesto il limite 20 MB e
autorizzato la relativa migrazione su `sndb`.

Il semplice aumento a 20 MB non risolveva la preparazione: MP4 e MOV HEVC/HDR
sintetici fallivano su iPhone quando copiati con estensione `.source`. Corretto
il percorso condiviso di importazione, entrambe le regressioni sono passate.
Build finale installata (Verifying 100%), app normale ripristinata. Alla richiesta
di riprovare lo stesso video il proprietario ha risposto: **«ok funziona»**.

Questa conferma attesta la risoluzione del flusso video segnalato. Non dichiara
ascolto VoiceOver, prova specifica audio/pausa/background, scadenza reale o matrice
viewer tra due account. M2.4 è implementata con prove sintetiche/RLS embedded;
la matrice completa resta aperta per queste voci.

## Prove automatiche datate

- `npm test`: 217 test passati, 15 file, nell'esecuzione finale del passaggio di consegne.
- `bash scripts/check-ios-session.sh`: 82 XCTest Linux passati; non runner Darwin.
- Build Darwin finale riuscita e installazione USB verificata.
- Diagnostica finale iPhone: 52 controlli, comprese importazione/conversione MP4 e MOV HEVC Main10 HLG.
- Run UI precedenti: 80 video/viewer, 28 fuori schermo, 28 foto scuro, 28 foto chiaro, 56 composer.
- Typecheck/lint e build web riusciti nei run precedenti documentati; non rieseguiti per soli Markdown.

## Contratto corrente e ripresa

Video fino a 20.000.000 byte / 20 secondi; sorgente iOS entro 64 MiB; foto a 3 MiB.
Quote utente/globale e RLS invariate. Migrazione `20261121183220_video_file_limit.sql`
applicata a `sndb` con autorizzazione esplicita e verificata dopo l'applicazione.
La galleria personale non è stata automatizzata e nessun video reale è stato
pubblicato dall'agente. Quota residua del servizio non osservabile.

Chiudere i gate nella [matrice](../IOS-M2-VERIFICA.md) prima di certificare M2
integrale; non rifare funzionalità accettate. Riferimenti tecnici:
[implementazione](ios-m2-video-views-2026-11-21.json),
[limite](ios-video-20mb-2026-11-21.json),
[correzione importazione](ios-video-import-fix-2026-11-21.json).
