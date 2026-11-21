# Graph Report - sn  (2026-11-21)

## Corpus Check
- 268 files · ~209,280 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: (none) 6, .resolved 2, .example 1)

## Summary
- 2528 nodes · 5831 edges · 195 communities (118 shown, 77 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 714 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `68ab3f97`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- APIClient
- api/[...path]/route.ts
- rules.ts
- chat-conversation.tsx
- 20260909094232_initial_social.sql
- types.ts
- MemoryTokenStore
- Sendable
- crypto/chat.ts
- SN — Piano app nativa iOS (SwiftUI)
- Prompt di progetto — "SN" (nome temporaneo)
- 20260926130000_collaborative_posts.sql
- events-panel.tsx
- language-provider.tsx
- 20261015170711_timed_account_bans.sql
- social-app.tsx
- package.json
- Funzionalità del Sistema
- MockAPI
- 20260923160225_circles.sql
- 20260926140000_expressiveness.sql
- compilerOptions
- PostCursor
- opencode.sn.json
- 20260925180000_event_details_and_album.sql
- devDependencies
- 20260911085314_chat_lifecycle.sql
- 20260913171500_group_chat_foundation.sql
- 20260925163701_simple_events.sql
- Data
- CodingKeys
- 20260913180500_encrypted_group_messages.sql
- public.claim_media_cleanup
- public.refresh_product_metrics
- 20260909201015_encrypted_chat.sql
- ap/[...path]/route.ts
- 20260909200015_ephemeral_chat.sql
- private.circle_image_available
- vitest
- Parte A — Supabase
- dependencies
- scripts
- 20260912155500_polls.sql
- 20260919135717_federation_withdrawal_queue.sql
- 20260921124522_federation_remote_objects.sql
- 20260920101500_federation_reactions.sql
- 20260926120000_user_digest.sql
- 20261001120000_reliable_shares_and_notifications.sql
- 20260914172524_group_message_notifications.sql
- public.bookmarks
- 20260922113000_federation_remote_moderation.sql
- @playwright/test
- 20260919134959_federation_delivery_queue.sql
- public.story_views
- 20260910090400_community_notes.sql
- public.enqueue_federated_activity
- 20260911174749_moderation_audit_log.sql
- 20260919134357_federation_inbox.sql
- .prettierrc.json
- 20260918085645_moderator_account_controls.sql
- private.before_signup
- 20260912153500_account_sessions.sql
- eslint.config.mjs
- posts_body_full_text
- 20260912164500_auth_rate_limits.sql
- public.federation_actor_keys
- postcss.config.mjs
- SN — manuale operativo del progetto
- TokenPair
- Risultati delle verifiche
- Control
- SN — Product
- .body
- next
- INDICE-DOCUMENTAZIONE.md
- Architettura e lavoro ancora necessario
- Decisioni del 9 settembre 2026
- Funzioni sociali successive al collaudo cloud
- Backup e ripristino
- PostDraft
- Piano di continuità — profili, carousel, Home e condivisione
- Piano di continuità — UX mobile, navigazione e registrazione
- 20261015171422_enforce_mfa_database_access.sql
- StorySlide
- Chat cifrata, protocollo v1
- SN
- Email di autenticazione e Resend
- PackageDescription
- M2 — Storie native iOS
- SN per iOS: SwiftUI e xtool
- AGENTS.md
- SN — percorso dal checkpoint all'App Store e alla manutenzione
- APIClientProtocol
- supabase.ts
- SKILL.md
- Sviluppo iOS di SN
- prepare-ios-dev.py
- 20261019134743_close_metadata_assurance_gaps.sql
- 20261019134742_separate_account_deletion_intent.sql
- backup.mjs
- group-chat-conversation.tsx
- check-ios-fixture-contrast.py
- Foundation
- DevelopmentNetworkTests
- test-ios-m1-runner.py
- check-ios-auth-ui.py
- check-ios-session.sh
- Riprendere SN — istruzioni per sessioni e modelli futuri
- run
- StoryVideoSurface
- M1RunnerTests
- Consolidamento del 27 ottobre 2026
- ApiError
- StoryVideo.swift
- .run
- FeedView.swift
- StoriesTests
- 13. Client iOS M1 — 23 ottobre 2026
- Stato iOS — punto di riferimento per le sessioni
- digest-panel.tsx
- ComposePostView
- StoryVideoController
- 4. Architettura e flussi
- Verifiche
- 9. Roadmap approvata e ordine di esecuzione
- Controlli sessione su Linux
- 6. Sicurezza, privacy e responsabilità
- 7. Configurazione e operatività
- SN — lavoro confermato
- Failure
- Indice e manutenzione della documentazione
- iOS M0.5 — prova di compatibilità crittografica
- engines
- ios-network-recovery-2026-10-27.md
- ios-m2-stories-read-2026-10-27.md
- SNApp
- Check M0 #1 — prima esecuzione su iPhone e diagnosi rete/backend
- set_dynamic_type
- PrivateStoryFile
- ios-m1-profile-race-2026-10-27.md
- run
- Sviluppo di app
- Collaudo M1 su iPhone — 24 ottobre 2026
- ios-m1-read-cancellation-2026-10-27.md
- SN con OpenCode
- NativeStory
- SN
- Interfaccia nativa iOS — incremento M1
- Accettazione M2.1 e arresto sessione
- Verifica storie native M2 — 21 novembre 2026
- run
- AuthCoordinator
- State
- ErrorMessages
- run
- NewPost
- 5. Funzionalità: stato reale

## God Nodes (most connected - your core abstractions)
1. `AuthCoordinator` - 134 edges
2. `MockAPI` - 121 edges
3. `MemoryTokenStore` - 58 edges
4. `AuthCoordinatorTests` - 53 edges
5. `ApiError` - 48 edges
6. `SocialApp()` - 43 edges
7. `TokenPair` - 41 edges
8. `checked()` - 37 edges
9. `POST()` - 34 edges
10. `NativeStory` - 33 edges

## Surprising Connections (you probably didn't know these)
- `4.8 Modifiche server` --references--> `sameOrigin()`  [INFERRED]
  docs/PIANO-APP-NATIVA.md → app/api/[...path]/route.ts
- `Interfaccia e dati` --references--> `SocialApp()`  [INFERRED]
  docs/MANUALE-PROGETTO.md → components/social-app.tsx
- `4.6 Logout e revoca (F2, F4)` --references--> `AuthCoordinator`  [INFERRED]
  docs/PIANO-APP-NATIVA.md → ios/SN/Auth/AuthCoordinator.swift
- `4.10 Modelli M0 (R5)` --references--> `LoginRequest`  [INFERRED]
  docs/PIANO-APP-NATIVA.md → ios/SN/Models/Session.swift
- `Automazione ripetibile` --references--> `APIClient`  [INFERRED]
  docs/IOS-M1-VERIFICA.md → ios/SN/Networking/APIClient.swift

## Import Cycles
- None detected.

## Communities (195 total, 77 thin omitted)

### Community 0 - "APIClient"
Cohesion: 0.20
Nodes (3): APIClient, .decoder, .encoder

### Community 1 - "api/[...path]/route.ts"
Cohesion: 0.14
Nodes (35): Context, dynamic, GET(), maxDuration, mfaState(), runtime, postCursorInput, userId (+27 more)

### Community 2 - "rules.ts"
Cohesion: 0.06
Nodes (80): clearChatStore(), ago(), applyDemo(), buildDemoDigest(), clearDemo(), demoDigestPeriod(), expireDemoBans(), initializeChat() (+72 more)

### Community 3 - "chat-conversation.tsx"
Cohesion: 0.12
Nodes (30): ChatConversation(), settingsChange(), ChatConversation, ACTION_FAILURE, actionErrorMessage(), chatAction(), syncConversation(), chatRequest() (+22 more)

### Community 4 - "20260909094232_initial_social.sql"
Cohesion: 0.06
Nodes (60): blocks_target, comments_author, comments_post, federation_due, follows_target, likes_post, media_owner, messages_recipient (+52 more)

### Community 5 - "types.ts"
Cohesion: 0.05
Nodes (36): AlbumItem, ChatGroup, ChatGroupInvite, ChatGroupReceipt, ChatSettings, CircleMember, CirclePost, CollaborativePost (+28 more)

### Community 6 - "MemoryTokenStore"
Cohesion: 0.21
Nodes (3): ProfilePostsPage, AuthCoordinatorTests, MemoryTokenStore

### Community 7 - "Sendable"
Cohesion: 0.16
Nodes (15): .homePosts, .regularPosts, CirclePostLink, FeedFollow, FeedMedia, FeedPost, .attachments, .date (+7 more)

### Community 8 - "crypto/chat.ts"
Cohesion: 0.14
Nodes (24): aad(), aes(), AnyChatContext, base64(), ChatContext, ClearMessage, GroupChatContext, LocalDevice (+16 more)

### Community 9 - "SN — Piano app nativa iOS (SwiftUI)"
Cohesion: 0.07
Nodes (27): 10. Recupero connessione M1 — 23 ottobre 2026, 11. Composer con avvisi — 24 ottobre 2026, 12. Consolidamento M1 — 24 ottobre 2026, 13. Archivio del proprio profilo — 24 ottobre 2026, 1. Direzione e vincoli, 2. Sequenza delle tappe, 3. Regole vincolanti, 4.10 Modelli M0 (R5) (+19 more)

### Community 10 - "Prompt di progetto — "SN" (nome temporaneo)"
Cohesion: 0.18
Nodes (11): Contesto e obiettivo, Decisione confermata: eliminazione in chat, Decisioni correnti che prevalgono sulle sezioni storiche, Filosofia di Design e UX: Coinvolgente ma Rispettosa del Tempo, Istruzioni Operative per lo Sviluppo, Politica sui Contenuti, Moderazione e Libertà di Espressione, Predisposizione per Pubblicità Etica (Sostenibilità Futura), Principi guida non negoziabili: (+3 more)

### Community 11 - "20260926130000_collaborative_posts.sql"
Cohesion: 0.18
Nodes (12): album_items_post_created, collaborators_user, private.album_item_available(), private.can_read_asset(), private.circle_image_available(), private.event_photo_available(), public.album_items, public.claim_media_cleanup() (+4 more)

### Community 12 - "events-panel.tsx"
Cohesion: 0.10
Nodes (27): CircleMark(), CirclePanel(), createCircle(), updateCircle(), uploadCircleImage(), CollaborationPanel(), addItem(), Props (+19 more)

### Community 13 - "language-provider.tsx"
Cohesion: 0.14
Nodes (20): metadata, RootLayout(), LanguageContext, LanguageProvider(), originalAttributes, originalText, renderedAttributes, renderedText (+12 more)

### Community 14 - "20261015170711_timed_account_bans.sql"
Cohesion: 0.14
Nodes (6): private.can_message(), private.can_see_author(), private.member(), public.moderation_accounts(), public.profile_connections(), public.receive_federated_activity()

### Community 15 - "social-app.tsx"
Cohesion: 0.07
Nodes (54): Demo(), Home(), AuthScreen(), Props, NotesReview(), PostNotes(), ReviewNote(), sourceHost() (+46 more)

### Community 16 - "package.json"
Cohesion: 0.10
Nodes (20): author, description, keywords, license, name, private, type, version (+12 more)

### Community 17 - "Funzionalità del Sistema"
Cohesion: 0.17
Nodes (12): 10. Messaggistica diretta: conservazione, Chat temporanea e stati, 1. Feed e Profili, 2. Storie con Autoplay e Player Avanzato, 3. Reels / Video Brevi, 4. Cerchie e spazi condivisi, 5. Eventi semplici, 6. Digest scelto dall’utente, 7. Post collaborativi e album condivisi (+4 more)

### Community 18 - "MockAPI"
Cohesion: 0.08
Nodes (12): FeedPage, APIError, .code, invalidResponse, .isConnectivityFailure, .isDefinitiveSessionFailure, .isUnauthorized, .mayHaveCommitted (+4 more)

### Community 19 - "20260923160225_circles.sql"
Cohesion: 0.15
Nodes (10): circle_members_circle_status, circle_members_user_status, circle_posts_circle_created, circle_posts_post, private.admins_circle(), private.can_see_post(), private.in_circle(), public.circle_members (+2 more)

### Community 20 - "20260926140000_expressiveness.sql"
Cohesion: 0.15
Nodes (13): comments_parent, private.can_react(), private.can_share(), private.comment_reply_guard(), public.mention_preferences, public.mentions, public.reactions, public.shares (+5 more)

### Community 21 - "compilerOptions"
Cohesion: 0.11
Nodes (18): compilerOptions, allowJs, esModuleInterop, incremental, isolatedModules, jsx, lib, module (+10 more)

### Community 22 - "PostCursor"
Cohesion: 0.21
Nodes (8): PostCursor, StoryAuthor, StoryViewer, .id, .name, StoryViewersPage, StoryViewersView, .body

### Community 23 - "opencode.sn.json"
Cohesion: 0.05
Nodes (43): agents, sn_ios, sn_plan, sn_quick, reasoning_effort, thinking, commands, sn-ios (+35 more)

### Community 24 - "20260925180000_event_details_and_album.sql"
Cohesion: 0.28
Nodes (6): event_photos_event_created, private.can_read_asset(), private.circle_image_available(), private.event_photo_available(), public.claim_media_cleanup(), public.event_photos

### Community 25 - "devDependencies"
Cohesion: 0.13
Nodes (15): devDependencies, agent-browser, @electric-sql/pglite, eslint, eslint-config-next, @playwright/test, prettier, supabase (+7 more)

### Community 26 - "20260911085314_chat_lifecycle.sql"
Cohesion: 0.21
Nodes (9): hidden_messages_message, message_states_recipient, message_states_sender, private.message_guard(), public.chat_receipt(), public.chat_settings, public.delete_chat_message(), public.hidden_messages (+1 more)

### Community 27 - "20260913171500_group_chat_foundation.sql"
Cohesion: 0.20
Nodes (8): chat_group_invites_invitee, chat_group_members_user, private.in_chat_group(), public.chat_group_invites, public.chat_group_members, public.chat_groups, public.create_chat_group(), public.remove_chat_group_member()

### Community 28 - "20260925163701_simple_events.sql"
Cohesion: 0.21
Nodes (9): event_responses_user, event_updates_event_created, events_circle_start, events_start, private.can_see_event(), public.create_event(), public.event_responses, public.event_updates (+1 more)

### Community 29 - "Data"
Cohesion: 0.17
Nodes (14): Crypto, CryptoKit, ChatClearMessage, ChatContext, ChatCrypto, ChatDevice, ChatLocalDevice, ChatMedia (+6 more)

### Community 30 - "CodingKeys"
Cohesion: 0.09
Nodes (25): CodingKeys, accessToken, circlePosts, code, displayName, expiresAt, factorId, follows (+17 more)

### Community 31 - "20260913180500_encrypted_group_messages.sql"
Cohesion: 0.23
Nodes (8): chat_group_messages_group, chat_group_receipts_user, private.group_message_guard(), private.shares_chat_group(), public.chat_group_message_receipts, public.chat_group_messages, sn_group_message_guard, sn_group_message_receipts

### Community 33 - "public.refresh_product_metrics"
Cohesion: 0.17
Nodes (3): public.explore_preferences, public.product_metrics_daily, public.refresh_product_metrics()

### Community 34 - "20260909201015_encrypted_chat.sql"
Cohesion: 0.21
Nodes (5): chat_devices_user, private.device_guard(), private.message_guard(), public.chat_devices, sn_device_guard

### Community 35 - "ap/[...path]/route.ts"
Cohesion: 0.06
Nodes (80): activityUrlValue, audienceValue, Context, dynamic, embeddedActivity, GET(), inboundActivity, POST() (+72 more)

### Community 36 - "20260909200015_ephemeral_chat.sql"
Cohesion: 0.31
Nodes (6): messages_expiry, private.can_read_asset(), private.message_guard(), public.claim_media_cleanup(), sn_message_guard, sn_post_exclusive_media

### Community 37 - "private.circle_image_available"
Cohesion: 0.33
Nodes (3): private.circle_image_available(), public.claim_media_cleanup(), public.create_circle()

### Community 38 - "vitest"
Cohesion: 0.10
Nodes (13): BodyTooLarge, readLimited(), vitest, fixture, from, subject, fixture, get() (+5 more)

### Community 39 - "Parte A — Supabase"
Cohesion: 0.07
Nodes (30): A10. Advisor, A11. Collaudo cloud, A12. Manutenzione e backup, A1. Progetto dedicato, A2. Chiavi API, A3. Reference e connessione, A4. Applicare le migrazioni, A5. URL di autenticazione (+22 more)

### Community 40 - "dependencies"
Cohesion: 0.20
Nodes (10): dependencies, @fontsource-variable/ibm-plex-sans, lucide-react, next, react, react-dom, server-only, @supabase/ssr (+2 more)

### Community 41 - "scripts"
Cohesion: 0.20
Nodes (10): scripts, backup, build, check, dev, lint, start, test (+2 more)

### Community 42 - "20260912155500_polls.sql"
Cohesion: 0.40
Nodes (6): poll_options_order, poll_votes_option, public.create_poll(), public.poll_options, public.poll_votes, public.polls

### Community 43 - "20260919135717_federation_withdrawal_queue.sql"
Cohesion: 0.33
Nodes (5): private.federation_withdrawals, private.queue_federation_withdrawal(), private.revoke_federation_profile(), sn_queue_federation_withdrawal, sn_revoke_federation_profile

### Community 44 - "20260921124522_federation_remote_objects.sql"
Cohesion: 0.31
Nodes (5): federation_inbox_remote_rate_idx, federation_remote_actor_keys_expiry_idx, federation_remote_objects_local_received_idx, public.federation_remote_actor_keys, public.federation_remote_objects

### Community 45 - "20260920101500_federation_reactions.sql"
Cohesion: 0.29
Nodes (3): public.federation_rejections, public.federation_remote_likes, public.receive_federated_activity()

### Community 46 - "20260926120000_user_digest.sql"
Cohesion: 0.39
Nodes (5): digest_deliveries_user_created, digest_sources_user, public.digest_deliveries, public.digest_preferences, public.digest_sources

### Community 47 - "20261001120000_reliable_shares_and_notifications.sql"
Cohesion: 0.29
Nodes (3): notifications_unique_connection, private.notify(), public.signup_invite_status()

### Community 48 - "20260914172524_group_message_notifications.sql"
Cohesion: 0.33
Nodes (3): notifications_group, private.notify_group_message(), sn_notify_group_message

### Community 49 - "public.bookmarks"
Cohesion: 0.43
Nodes (4): bookmarks_post, bookmarks_saved_order, public.bookmarks, sn_bookmark_limit

### Community 54 - "public.story_views"
Cohesion: 0.47
Nodes (3): public.story_views, story_views_story_time, story_views_viewer_time

### Community 59 - ".prettierrc.json"
Cohesion: 0.50
Nodes (3): printWidth, singleQuote, trailingComma

### Community 91 - "SN — manuale operativo del progetto"
Cohesion: 0.11
Nodes (19): 10. Regole pratiche per chi interviene, 11. Riferimenti di progetto, 12. Audit di sicurezza del 19 ottobre 2026, 1. In breve, 2. Avvio rapido e orientamento, 3. Mappa del repository, 8. Test e livello di evidenza, Accettazione del proprietario — 27 ottobre 2026, fine sessione (+11 more)

### Community 92 - "TokenPair"
Cohesion: 0.12
Nodes (6): 4.9 Modifiche iOS, KeychainTokenStore, .baseQuery, TokenStore, TokenPair, .expiryDate

### Community 93 - "Risultati delle verifiche"
Cohesion: 0.07
Nodes (30): 10 settembre 2026 — salvati e avvisi, 11 settembre 2026 — backup e ripristino, 11 settembre 2026 — ciclo di vita della chat, 11 settembre 2026 — recupero account, 11 settembre 2026 — registro di moderazione, 11 settembre 2026 — ricerca full-text, 15 ottobre 2026 — allineamento documentazione e OpenCode, 15 ottobre 2026 — avvisi SECURITY DEFINER e bypass MFA (+22 more)

### Community 94 - "Control"
Cohesion: 0.06
Nodes (22): ChatCryptoError, expired, invalidAttachment, invalidPacket, missingKey, TokenStoreError, keychain, Control (+14 more)

### Community 95 - "SN — Product"
Cohesion: 0.13
Nodes (15): Brand Commitments, Capabilities and Constraints, Decisioni aperte sulla chat, Evidence on Hand, Experience Requirements, Open Decisions, Operating Context, Platform (+7 more)

### Community 96 - ".body"
Cohesion: 0.13
Nodes (17): Layout, .body, MfaCode, FeedView, .body, PostRow, LoginView, .body (+9 more)

### Community 97 - "next"
Cohesion: 0.10
Nodes (12): AccountSession, Enrollment, Factor, mfaRequest(), MfaState, SecuritySettings(), sessionDate(), sessionsRequest() (+4 more)

### Community 99 - "Architettura e lavoro ancora necessario"
Cohesion: 0.29
Nodes (7): App nativa: adapter bearer (M0, lato server), Architettura e lavoro ancora necessario, Bootstrap M1 nativo — 27 ottobre 2026, Client iOS e prova crittografica (15 ottobre 2026), Confini, Funzioni future e limiti attuali, Sicurezza e confini dei test

### Community 100 - "Decisioni del 9 settembre 2026"
Cohesion: 0.22
Nodes (9): 15 ottobre 2026 — stato nativo e moderazione, Aggiornamento del 10 settembre 2026, Aggiornamento del 24 settembre 2026 — sezioni 5–9, Aggiornamento dell’11 settembre 2026 — requisiti chat, Chat effimera e allegati, Decisioni del 9 settembre 2026, Gestione degli account, Note della comunità (+1 more)

### Community 101 - "Funzioni sociali successive al collaudo cloud"
Cohesion: 0.29
Nodes (7): 4. Cerchie e spazi condivisi, 5. Eventi semplici, 6. Digest scelto dall'utente — implementato in locale, 7. Post collaborativi e album condivisi — implementati in locale, 8. Conversazioni più espressive — implementate in locale, 9. Scoperta intenzionale e salute del prodotto — implementata in locale, Funzioni sociali successive al collaudo cloud

### Community 102 - "Backup e ripristino"
Cohesion: 0.50
Nodes (4): Backup e ripristino, Esecuzione, Preparazione, Prova di ripristino

### Community 103 - "PostDraft"
Cohesion: 0.19
Nodes (7): PostDraft, .attachment, .bodyLimit, .canPublish, .hasChanges, .warning, PostDraftTests

### Community 104 - "Piano di continuità — profili, carousel, Home e condivisione"
Cohesion: 0.40
Nodes (5): Esito, Obiettivi, Piano di continuità — profili, carousel, Home e condivisione, Stato, Vincoli

### Community 105 - "Piano di continuità — UX mobile, navigazione e registrazione"
Cohesion: 0.40
Nodes (5): Obiettivi, Piano di continuità — UX mobile, navigazione e registrazione, Stato, Verifica conclusiva, Vincoli

### Community 107 - "StorySlide"
Cohesion: 0.14
Nodes (9): StoriesSection, .body, StoryPlayer, .body, StoryPlayerControlStyle, StorySelection, StorySlide, .allowed (+1 more)

### Community 108 - "Chat cifrata, protocollo v1"
Cohesion: 0.33
Nodes (6): Chat cifrata, protocollo v1, Client iOS M0.5 — 15 ottobre 2026, Conservazione, Estensione del protocollo — 11 settembre 2026, Fonti tecniche, Identità e nuovi browser

### Community 109 - "SN"
Cohesion: 0.33
Nodes (6): Client iOS, Documentazione, Produzione, Prova la demo, SN, Sviluppo

### Community 110 - "Email di autenticazione e Resend"
Cohesion: 0.67
Nodes (3): Configurazione del progetto SN su Supabase, Email di autenticazione e Resend, Mittente

### Community 112 - "M2 — Storie native iOS"
Cohesion: 0.11
Nodes (18): 1. Obiettivo e confine, 2. Prerequisito M1, 3. Riuso e lacune osservate, 4. Contratto HTTP proposto, da finalizzare prima del codice, 5. Incrementi e condizioni di uscita, 6. Matrice di accettazione, 7. Verifica e registrazione, 8. Primo passo per la prossima sessione (+10 more)

### Community 113 - "SN per iOS: SwiftUI e xtool"
Cohesion: 0.06
Nodes (36): Accettazione del proprietario — 27 ottobre 2026, fine sessione, Adapter M1 e prossimo passo, Ambiente e build M2.2 — 21 novembre 2026, Ambiente e struttura, Arresto completo delle verifiche scadute, Automazione del 26 ottobre 2026, Avvisi: rivelazione reversibile e prova automatica, Bootstrap nativo limitato a M1 (+28 more)

### Community 115 - "AGENTS.md"
Cohesion: 0.29
Nodes (6): Documentazione e passaggio di consegne, graphify, iOS su Linux, Project Instructions, Ripresa e strumenti — 14 novembre 2026, This is NOT the Next.js you know

### Community 116 - "SN — percorso dal checkpoint all'App Store e alla manutenzione"
Cohesion: 0.12
Nodes (17): 10. Manutenzione e aggiornamenti dopo il rilascio, 11. Checkpoint di ogni sessione e budget, 12. Fonti ufficiali da ricontrollare prima dei gate esterni, 1. Punto raggiunto e prove disponibili, 2. Regole per tutto il percorso, 3. M2.2 — prossimo incremento: pubblicazione foto, 4. M2.3 e M2.4 — completare le storie, 5. Parità successiva: ordine proposto, da dettagliare un incremento alla volta (+9 more)

### Community 118 - "supabase.ts"
Cohesion: 0.19
Nodes (18): metadata, PasswordPage(), GET(), UpdatePassword(), F. Funzionalità prodotto approvate, dopo l’affidabilità, 4.12 Ordine di esecuzione, accountForToken(), activeAccount() (+10 more)

### Community 120 - "Sviluppo iOS di SN"
Cohesion: 0.67
Nodes (3): Metodo, Stato e incremento successivo, Sviluppo iOS di SN

### Community 121 - "prepare-ios-dev.py"
Cohesion: 0.19
Nodes (6): backend_ready(), command(), main(), NoRedirect, select_host(), update_config()

### Community 128 - "backup.mjs"
Cohesion: 0.13
Nodes (15): @electric-sql/pglite, files, fromProject, outputDir, stamp, downloadStorageObjects(), listStorageObjects(), safeStoragePath() (+7 more)

### Community 129 - "group-chat-conversation.tsx"
Cohesion: 0.25
Nodes (13): GroupChatConversation(), groupRequest(), OpenGroupMessage, openMessages(), demoGroups(), GroupChatPanel(), groupsRequest(), Avatar() (+5 more)

### Community 130 - "check-ios-fixture-contrast.py"
Cohesion: 0.43
Nodes (3): luminance(), measure(), ratio()

### Community 131 - "Foundation"
Cohesion: 0.10
Nodes (7): Combine, Foundation, FoundationNetworking, InteropFixtures, AppConfig, StoryVideoFixture, APIErrorBody

### Community 133 - "test-ios-m1-runner.py"
Cohesion: 0.14
Nodes (4): execute(), main(), run(), save()

### Community 134 - "check-ios-auth-ui.py"
Cohesion: 0.21
Nodes (4): fixture_visible(), run(), warning_actions(), run()

### Community 136 - "Riprendere SN — istruzioni per sessioni e modelli futuri"
Cohesion: 0.15
Nodes (13): Accettazione del proprietario — 27 ottobre 2026, fine sessione, Checkpoint strumenti e memoria — 14 novembre 2026, Chiusura di ogni sessione, Comandi e significato delle prove, Lettura iniziale, Limite video portato a 20 MB — 21 novembre 2026, Primo lavoro ancora necessario, Prompt breve pronto da usare (+5 more)

### Community 137 - "run"
Cohesion: 0.54
Nodes (8): run(), capture(), check(), guard_fixture(), more(), page(), snapshot(), tap()

### Community 138 - "StoryVideoSurface"
Cohesion: 0.21
Nodes (5): Coordinator, StoryVideoSurface, Surface, .layerClass, .videoLayer

### Community 140 - "Consolidamento del 27 ottobre 2026"
Cohesion: 0.15
Nodes (13): Arresto completo delle verifiche scadute, Avvisi: rivelazione reversibile e prova automatica, Bootstrap nativo limitato a M1, Consolidamento del 27 ottobre 2026, Errori di salvataggio sessione visibili e recuperabili, MFA: uscita, incolla e collaudo UI senza dati personali, Nuovo accesso durante una lettura precedente, Preparazione foto fuori dall’interfaccia (+5 more)

### Community 141 - "ApiError"
Cohesion: 0.14
Nodes (25): body(), enforceAuthRate(), errorResponse(), json(), nativeAuth(), POST(), sameOrigin(), Blocco 2 — server SN: backend Supabase non raggiungibile (+17 more)

### Community 142 - "StoryVideo.swift"
Cohesion: 0.19
Nodes (7): AVKit, CoreTransferable, ExportSessionBox, StoryVideoPreparation, PhotosUI, SwiftUI, UniformTypeIdentifiers

### Community 143 - ".run"
Cohesion: 0.22
Nodes (8): ChatInteropProbe, Failure, check, Fixture, Reply, Report, Vector, ChatCryptoTests

### Community 144 - "FeedView.swift"
Cohesion: 0.11
Nodes (14): AVFoundation, ImageIO, M1DeviceChecks, ComposerPresentation, .id, post, story, PhotoPreparation (+6 more)

### Community 146 - "13. Client iOS M1 — 23 ottobre 2026"
Cohesion: 0.29
Nodes (7): 13. Client iOS M1 — 23 ottobre 2026, Consolidamento iOS — 23 ottobre 2026, Consolidamento M1, incremento 1 — 24 ottobre 2026, Consolidamento M1, incremento 2 — 24 ottobre 2026, Consolidamento M1, incremento 3 — 24 ottobre 2026, Recupero connessione iOS — 23 ottobre 2026, Ripresa iOS — 24 ottobre 2026

### Community 147 - "Stato iOS — punto di riferimento per le sessioni"
Cohesion: 0.17
Nodes (12): Accettazione del proprietario — 27 ottobre 2026, fine sessione, Ambiente e regole di ripresa, Chiusura M1: lavoro immediato, Contratti già presenti, Incremento M2.1 — contratto di lettura, Limite video portato a 20 MB — 21 novembre 2026, M2.2 — 21 novembre 2026, M2.3 e M2.4 — 21 novembre 2026 (+4 more)

### Community 148 - "digest-panel.tsx"
Cohesion: 0.22
Nodes (7): channelLabels, DigestPanel(), frequencyLabels, Props, reasonFor(), DigestPanel, DigestItem

### Community 151 - "4. Architettura e flussi"
Cohesion: 0.29
Nodes (7): 4. Architettura e flussi, API principali, Ban degli account (15 ottobre 2026), Database e migrazioni, Interfaccia e dati, Server e autenticazione, Verifica avvisi Supabase e MFA database (15 ottobre 2026)

### Community 152 - "Verifiche"
Cohesion: 0.50
Nodes (4): Client iOS, Da eseguire sul progetto Supabase dedicato, Eseguibili in locale, Verifiche

### Community 153 - "9. Roadmap approvata e ordine di esecuzione"
Cohesion: 0.29
Nodes (7): 9. Roadmap approvata e ordine di esecuzione, A. Cerchie completate in locale, Ambiente iOS al 15 ottobre 2026 (storico; superato dallo stato corrente), B. Allineare e collaudare il cloud dedicato, C. Rendere operativa la manutenzione, D. Validare la federazione prima di attivarla, E. Decisioni per l’apertura

### Community 155 - "6. Sicurezza, privacy e responsabilità"
Cohesion: 0.50
Nodes (4): 6. Sicurezza, privacy e responsabilità, Federazione: limiti e posture, Garanzie implementate e confini, Gestione incidente

### Community 156 - "7. Configurazione e operatività"
Cohesion: 0.67
Nodes (3): 7. Configurazione e operatività, Collegamento e stato cloud, Manutenzione, backup e deploy

### Community 157 - "SN — lavoro confermato"
Cohesion: 0.22
Nodes (9): Federazione: trasporto locale in anteprima, Implementato localmente: conservazione e stati della chat, Prima dell’apertura federata, Prossimi passi, in ordine, SN — lavoro confermato, Verifica e pubblicazione, Follow, Requested Capabilities and Sequencing (+1 more)

### Community 158 - "Failure"
Cohesion: 0.25
Nodes (5): Failure, conversion, duration, .errorDescription, sourceTooLarge

### Community 159 - "Indice e manutenzione della documentazione"
Cohesion: 0.50
Nodes (4): Documenti mantenuti revisionati, Indice e manutenzione della documentazione, Obsidian, Punti di ingresso

### Community 160 - "iOS M0.5 — prova di compatibilità crittografica"
Cohesion: 0.18
Nodes (7): iOS M0.5 — prova di compatibilità crittografica, Prova su iPhone, Stato al 15 ottobre 2026, Struttura, Verifica locale ripetibile, CryptoProbeDiagnostics, SNChatCrypto

### Community 164 - "SNApp"
Cohesion: 0.25
Nodes (3): Colors, SNApp, .fixtureStateLabel

### Community 165 - "Check M0 #1 — prima esecuzione su iPhone e diagnosi rete/backend"
Cohesion: 0.15
Nodes (12): 1. Obiettivo dell'incremento, 2. Ambiente verificato, 3. Cosa è stato eseguito e con quale esito, 4. Diagnosi dei blocchi (con prove), 5. Livelli di verifica, 6. Prossimo passo, 7. Note operative riutilizzabili, 8. Stato del repository (+4 more)

### Community 166 - "set_dynamic_type"
Cohesion: 0.24
Nodes (3): set_dynamic_type(), Device, SettingsTests

### Community 167 - "PrivateStoryFile"
Cohesion: 0.36
Nodes (3): PrivateStoryFile, StoryMovie, .transferRepresentation

### Community 170 - "run"
Cohesion: 0.80
Nodes (5): run(), check(), media_requests(), snapshot(), tap_word()

### Community 171 - "Sviluppo di app"
Cohesion: 0.22
Nodes (7): Esito delle prove, Matrice delle verifiche, SN: comandi esistenti, da scegliere secondo il diff, Ciclo di lavoro, Confini operativi, Scelta delle skill, Sviluppo di app

### Community 172 - "Collaudo M1 su iPhone — 24 ottobre 2026"
Cohesion: 0.22
Nodes (9): Accettazione del proprietario — 27 ottobre 2026, fine sessione, Automazione ripetibile, Chiusura M1 — verifica finale del 27 ottobre sera, Collaudo M1 su iPhone — 24 ottobre 2026, Consolidamento serale del 27 ottobre 2026, Difetto riprodotto e corretto, Limiti ancora aperti, Perimetro ed evidenze (+1 more)

### Community 174 - "SN con OpenCode"
Cohesion: 0.25
Nodes (8): Automazione browser e desktop, Comandi e workflow, Fonti, Protezione file e consumo, Ripresa, Skill installate e integrazione, SN con OpenCode, Verifica del passaggio di consegne

### Community 175 - "NativeStory"
Cohesion: 0.19
Nodes (7): NativeStory, .authorName, .expiry, .warning, StoryPlayback, .progress, .body

### Community 182 - "Interfaccia nativa iOS — incremento M1"
Cohesion: 0.25
Nodes (8): Components, Do's and Don'ts, Elevation & Depth, Evidenza e limiti della registrazione, Interfaccia nativa iOS — incremento M1, Overview, Shapes, Typography

### Community 184 - "Verifica storie native M2 — 21 novembre 2026"
Cohesion: 0.40
Nodes (5): Aggiornamento limite video, Contratto implementato, Matrice del punto 6, Prove e ripresa, Verifica storie native M2 — 21 novembre 2026

### Community 185 - "run"
Cohesion: 1.00
Nodes (4): run(), check(), snapshot(), tap_word()

### Community 188 - "State"
Cohesion: 0.40
Nodes (5): State, loading, mfaRequired, signedIn, signedOut

### Community 189 - "ErrorMessages"
Cohesion: 0.25
Nodes (5): ErrorMessages, .language, Language, en, it

### Community 191 - "run"
Cohesion: 0.67
Nodes (6): run(), check(), network(), private_file(), snapshot(), tap_word()

### Community 192 - "NewPost"
Cohesion: 0.10
Nodes (16): CodingKeys, body, expires_at, id, media, recipient_id, retention, revision (+8 more)

## Knowledge Gaps
- **108 isolated node(s):** `CryptoKit`, `Crypto`, `invalidPacket`, `missingKey`, `expired` (+103 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 996 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **77 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AuthCoordinator` connect `AuthCoordinator` to `Foundation`, `MemoryTokenStore`, `Sendable`, `SN — Piano app nativa iOS (SwiftUI)`, `FeedView.swift`, `StoriesTests`, `MockAPI`, `ComposePostView`, `PostCursor`, `StoryVideoController`, `Data`, `SNApp`, `.testLateOfflineRefreshCannotRestoreLoggedOutSession`, `NativeStory`, `State`, `TokenPair`, `Control`, `.body`, `StorySlide`, `APIClientProtocol`, `supabase.ts`, `.logout`?**
  _High betweenness centrality (0.211) - this node is a cross-community bridge._
- **Are the 60 inferred relationships involving `AuthCoordinator` (e.g. with `4.12 Ordine di esecuzione` and `4.6 Logout e revoca (F2, F4)`) actually correct?**
  _`AuthCoordinator` has 60 INFERRED edges - model-reasoned connections that need verification._
- **What connects `CryptoKit`, `Crypto`, `invalidPacket` to the rest of the system?**
  _108 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `api/[...path]/route.ts` be split into smaller, more focused modules?**
  _Cohesion score 0.14268292682926828 - nodes in this community are weakly interconnected._
- **Why does `4.12 Ordine di esecuzione` connect `supabase.ts` to `APIClient`, `SN — Piano app nativa iOS (SwiftUI)`, `ApiError`, `AuthCoordinator`, `TokenPair`?**
  _High betweenness centrality (0.201) - this node is a cross-community bridge._
- **Are the 47 inferred relationships involving `MockAPI` (e.g. with `.testAmbiguousPublicationIsNotAutomaticallyRetried()` and `.testCachedImageDoesNotPretendConnectionRecovered()`) actually correct?**
  _`MockAPI` has 47 INFERRED edges - model-reasoned connections that need verification._
- **Should `rules.ts` be split into smaller, more focused modules?**
  _Cohesion score 0.05693664795509222 - nodes in this community are weakly interconnected._