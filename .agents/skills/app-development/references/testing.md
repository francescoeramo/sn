# Matrice delle verifiche

I comandi sono esempi: prima conferma manifest, script CI e tool installati.
Non creare un secondo sistema di build se il progetto ne possiede uno.
Non eseguire tutti i linguaggi su ogni progetto e non installare toolchain
globali per una verifica non pertinente. Non aprire configurazioni segrete.

| Stack | Controlli automatici tipici | Prova del flusso |
| --- | --- | --- |
| TypeScript / JavaScript | script npm/pnpm/bun del lockfile; lint, typecheck, Vitest/Jest, build | Playwright su demo/staging sintetico, desktop e mobile; API e autorizzazioni separate |
| Python | runner configurato, pytest mirato, ruff, mypy se già usato | API con client test, fixture temporanee e DB isolato; timeout e cleanup processi |
| Swift / iOS | SwiftPM e XCTest dove compatibili, build Darwin con toolchain esistente | iPhone con fixture interne; Keychain, SwiftUI e VoiceOver distinti dal test Linux |
| Kotlin / Java | wrapper Gradle/Maven esistente, unit test, lint e assemble | test strumentati su target disponibile; permessi, lifecycle e cambio configurazione |
| Dart / Flutter | dart format in modalità check, flutter analyze, flutter test | integration_test su piattaforma effettivamente disponibile |
| Go | go test ./... o package mirati, go vet, build; race dove supportato e pertinente | handler e DB test, cancellazione/context e concorrenza |
| Rust | cargo fmt --check, cargo clippy con policy CI, cargo test, cargo build | errori e resource cleanup, integration test con fixture isolate |
| C# / .NET | dotnet restore/build/test secondo solution e lockfile | API/DB isolato e piattaforma UI supportata |
| C / C++ | preset CMake o build esistente, ctest e sanitizer se configurato | limiti input, memoria e concorrenza pertinenti |
| SQL | runner DB reale o embedded già adottato, migrazioni da zero e upgrade | ruoli diversi, RLS, rollback/compatibilità, race su DB multi-connessione |

## SN: comandi esistenti, da scegliere secondo il diff

- Web/server: npm run lint, npm run typecheck, npm test -- <test-mirato>,
  npm run build. npm run check li combina; non ripeterli dopo un check verde
  senza nuovi cambiamenti. E2E: npm run test:e2e secondo playwright.config.ts.
- Swift sessione/HTTP: bash scripts/check-ios-session.sh; shim Combine Linux,
  non SwiftUI/Keychain. Crypto: swift test --package-path ios/ChatCrypto, solo
  se il diff la riguarda; non rigenerare vettori M0.5 già accettati.
- Build iOS: cd ios e xtool dev build, una build alla volta. Il runner
  python scripts/check-ios-m1.py aggrega verifiche locali; leggere il parser
  e ios/README.md prima di usare flag device. Non inventare runner M2.
- CI attuale: regressioni Python dei runner, lint, typecheck, Vitest, audit,
  build e Playwright. CI Linux non certifica build Darwin o runtime iPhone.

## Esito delle prove

Scrivi per ogni gate: comando, ambiente, revisione, exit code, risultato e limite.
Non contare skip come successi. Mantieni fixture private e log locali fuori
dal repository; pubblica soltanto riepiloghi sintetici ripuliti.
Per errori ambigui di scrittura verifica prima lo stato, senza retry ciechi.
Ferma server e processi di prova creati dalla sessione, anche nei timeout.
