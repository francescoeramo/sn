# Controlli sessione su Linux

<!-- sn-ios-context:start -->
> **Checkpoint iOS — 2 dicembre 2026.** La chat diretta sincronizzata supporta
> foto cifrate, messaggi temporanei, eliminazione, orari e recupero degli invii incerti.
> Il prossimo incremento è la chat di gruppo cifrata. Il collaudo con due account
> su Supabase resta aperto. [Stato e verifiche](../../docs/STATO-IOS.md) · [Ripresa](../../docs/PROSSIMA-SESSIONE.md)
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
