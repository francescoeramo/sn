# Controlli sessione su Linux

<!-- sn-ios-context:start -->
> **Stato iOS al 21 novembre 2026:** M1 chiusa per lo sviluppo; M2 foto e video
> implementati e confermati funzionanti dal proprietario. Viewer privati implementati.
> Video: 20 MB / 20 s; importazione MP4 e HEVC/HDR corretta e verificata su iPhone.
> [Stato](../../docs/STATO-IOS.md) · [Piano M2](../../docs/PIANO-IOS-M2.md) · [Ripresa](../../docs/PROSSIMA-SESSIONE.md)
> Restano VoiceOver, background e matrice cloud multi-account; i verbali datati sotto sono storici.
<!-- sn-ios-context:end -->

`bash scripts/check-ios-session.sh` esegue gli XCTest di `ios/SNTests` sul codice
reale di AuthCoordinator, modelli, errori e protocolli, con store/API in memoria.
Non richiede rete, SDK Apple o dipendenze esterne.

Il pacchetto temporaneo usa uno shim minimo di Combine: conserva i valori di
`@Published`, ma non simula notifiche, SwiftUI o scheduling del rendering.
Questi test verificano logica asincrona, modelli/bozza e percorsi di APIClient con
URLSession reale e trasporto sintetico. Non verificano Keychain reale, rete cloud,
SwiftUI, firma o runtime iPhone. Il runner Darwin resta distinto. Il numero corrente
di test è riportato nei verbali datati, non dedotto dalla riuscita della build.

## Incremento storie del 27 ottobre sera

68 XCTest Linux superati, inclusi nove casi storie: clock controllato, consenso,
pausa/background/VoiceOver, scadenza/frazioni/offset, JSON nullable, pagine, errore,
logout tardivo e trasporto HTTP. Il runner copia ora anche Models/Story.swift.
Le 56 prove UI iPhone separate non sono eseguite da questo shim: usare
scripts/check-ios-m2-player.py con il Python pymobiledevice3 e la build installata.
