# Backup e ripristino

<!-- sn-ios-context:start -->
> **Stato iOS al 21 novembre 2026:** M1 chiusa per lo sviluppo; M2 foto e video
> implementati e confermati funzionanti dal proprietario. Viewer privati implementati.
> Video: 20 MB / 20 s; importazione MP4 e HEVC/HDR corretta e verificata su iPhone.
> [Stato](STATO-IOS.md) · [Piano M2](PIANO-IOS-M2.md) · [Ripresa](PROSSIMA-SESSIONE.md)
> Restano VoiceOver, background e matrice cloud multi-account; i verbali datati sotto sono storici.
<!-- sn-ios-context:end -->

Il piano Free di Supabase richiede un export periodico gestito da SN. Il comando del progetto produce tre dump SQL, scarica gli oggetti del bucket privato `media`, aggiunge un manifesto con hash SHA-256 e cifra tutto per una chiave GPG prima di conservarlo.

## Preparazione

1. Crea una chiave GPG dedicata al backup e conserva la chiave privata fuori dal server che esegue gli export.
2. Copia dal pannello Supabase la connessione Session pooler del progetto SN. Codifica i caratteri speciali della password nell’URL.
3. Scegli una cartella assoluta fuori dal repository, su un volume cifrato o sincronizzato verso una destinazione privata.

## Esecuzione

```bash
SUPABASE_DB_URL='postgresql://…' \
SUPABASE_URL='https://progetto.supabase.co' \
SUPABASE_SERVICE_ROLE_KEY='…' \
SN_BACKUP_RECIPIENT='backup@sn.example' \
npm run backup -- /percorso/backup-sn
```

Programma il comando almeno una volta al giorno durante la beta. Non salvare `SUPABASE_DB_URL` o `SUPABASE_SERVICE_ROLE_KEY` nel repository o nei log. Copia l’archivio cifrato anche su una seconda destinazione e conserva almeno sette versioni giornaliere.

L’archivio contiene i dump, `storage/media/` e un manifesto con checksum e conteggi. Il comando si interrompe se incontra un nome oggetto non sicuro o se il bucket supera 800 MiB, il tetto previsto per la beta. Le chiavi E2EE private restano nei browser e non entrano nel backup server.

## Prova di ripristino

Esegui la prova su un progetto Supabase temporaneo senza utenti reali:

1. Decifra l’archivio con `gpg --decrypt` ed estrailo in una cartella temporanea protetta.
2. Confronta gli SHA-256 dei dump e di ogni file in `storage/media/` con `manifest.json`.
3. Ripristina con `psql --single-transaction --variable ON_ERROR_STOP=1`, caricando nell’ordine ruoli, schema e dati. Prima dei dati imposta `session_replication_role = replica` come indicato dalla guida Supabase.
4. Riapplica le impostazioni Auth, SMTP, Redirect URLs, segreti e manutenzione: non fanno parte del dump.
5. Carica gli oggetti nella stessa chiave del bucket privato `media`, poi verifica accesso, inviti, RLS, allegati e conteggi. Distruggi il progetto di prova e tutti i file in chiaro dopo aver registrato data ed esito.

Una prova trimestrale evita di scoprire durante un incidente che un archivio non è leggibile o che manca la copia degli oggetti Storage.
