---
name: sn-ios-xtool
description: Sviluppa e verifica il client iOS SwiftUI di SN con SwiftPM e xtool su Linux. Usa per modifiche in ios/, errori del compilatore Darwin o prove su iPhone USB.
---

# SN con xtool

Leggi `docs/STATO-IOS.md` per stato/gate e `ios/README.md` per ambiente, comandi ed
evidenze. Per una ripresa leggi `docs/PROSSIMA-SESSIONE.md`; il contratto è in
`docs/PIANO-APP-NATIVA.md`; per la fetta M3.1 corrente usare
`docs/evidence/ios-profile-edit-2026-11-24.md`, per lo storico storie `docs/PIANO-IOS-M2.md`.

Checkpoint 24 novembre 2026: M2 player confermato anche per audio/pausa,
background e VoiceOver; viewer cloud multi-account aperti. Modifica nome/biografia
M3.1 installata e verificata con fixture. Prova reale/accessibilità del nuovo form
e prossimo incremento in STATO-IOS.md; i vecchi prompt M2 non prevalgono.
Per installare usare la copia ufficiale 1.24.0 separata, descritta nel README;
la vecchia copia predefinita può fallire il provisioning Apple con -29003.
Se manca la copia in /tmp, scaricarla dalla release ufficiale e verificarne il checksum
riportato nel README; conservare toolchain e SDK di compilazione esistenti.
Non rigenerare vettori M0.5 o ripetere tappe concluse senza regressione.

- Progetto SwiftPM in `ios/`; usa toolchain, SDK e lockfile esistenti. Prima di
  codice verifica versioni effettive senza esporre Apple ID, team o token.
- Compila da `ios/` con `xtool dev build`, una build alla volta. Per il device usa
  `xtool devices --usb --no-wait`; per firma/installazione usare
  `/tmp/sn-xtool124/squashfs-root/AppRun install --usb ios/xtool/SN.app` dalla root,
  distinguendo build, installazione verificata e prova runtime. Non inventare test device mancanti.
- SwiftUI, URLSession e Codable; logica di dominio sul server. Token Keychain,
  refresh single-flight, epoch, MFA pendente e recupero salvataggio preservati.
  HTTP effimero, media RAM; nessun retry automatico delle scritture ambigue.
- Le API M1 sono già bearer: non rifarne gli adapter. Gli endpoint M2 sono implementati:
  preservare allowlist mirata, bearer verificato,
  MFA/RLS/no-store, senza fallback cookie e senza rimuovere Origin dal web.
- Il telefono deve raggiungere il backend: localhost nell'app è l'iPhone.
  Ricontrolla rete/servizio prima di cambiare endpoint; non spostare il backend
  tra USB e Wi-Fi automaticamente. Le autorizzazioni di rete restano quelle della sessione.
- Non reinstallare toolchain, usare VM macOS, xcodebuild, simctl o CocoaPods.
  Non aggiungere il prefisso di firma XTL al bundle ID.
- Conserva modifiche preesistenti e `creaInvito.txt`; niente pubblicazione,
  modifiche cloud o protocollo E2EE come effetto collaterale del client.
- `bash scripts/check-ios-session.sh` esegue XCTest sessione/HTTP Linux con shim
  Combine e trasporto sintetico: non prova SwiftUI o Keychain reale.
  `swift test --package-path ios/ChatCrypto` è la suite crypto Linux separata.
  Runner Darwin e prove iPhone vanno attestati distintamente.
- Per automazioni iPhone usa solo fixture interne riconoscibili; niente scansioni
  AX o navigazione automatica della galleria/superfici personali. Picker e ascolto
  VoiceOver sono controlli manuali. Ripristina l'avvio normale dopo le fixture.

Aggiorna stato e verbali solo con prove realmente eseguite. Nel vault Obsidian
conserva il piccolo grafo di documentazione; non riesportare i nodi Graphify.

Fonti del tool: https://github.com/xtool-org/xtool e https://xtool.sh/.
