# Inclusive Learning System Diagram (0.8.0)

Date: 2026-12-31. Version 0.8.0. Approved cloud backend: Supabase (ADR-007). This replaces the earlier M1–M3 diagram that showed the ASP.NET Core proxy and seed lessons.

## 1. Runtime components

```mermaid
flowchart LR
    subgraph Device["Android / iOS device"]
        UI["Flutter UI<br/>Home · AI Chat · Study Library · Profile"]
        DB[("Encrypted Drift DB<br/>owner-scoped")]
        AISvc["AiChatService<br/>routing, retries, circuit breaker"]
        Edge["Supabase Edge Function<br/>ai-chat"]
        Gemini["Gemini API<br/>server key"]
        Direct["Gemini API<br/>optional personal key"]
        Qwen["On-device Qwen3 0.6B<br/>English only"]
        Coach["OfflineStudyCoach<br/>English · Roman Urdu · Urdu"]
        Sync["SyncService<br/>pull before push"]
        OCR["ML Kit OCR + PDF text"]
        Speech["Read aloud + Dictation"]
    end
    subgraph Supabase["Supabase project (approved)"]
        Auth["Supabase Auth"]
        PG[("Postgres + RLS<br/>profiles, preferences, notes,<br/>study_sets, chats, messages,<br/>ai_rate_limits")]
        Storage[("Private Storage<br/>profile-avatars")]
        RPC["consume_ai_rate_limit()<br/>delete_my_account()"]
    end

    UI --> DB
    UI --> OCR --> DB
    UI --> Speech
    UI --> AISvc
    AISvc --> Qwen
    AISvc --> Coach
    AISvc -- "session JWT" --> Edge
    Edge -- "server secret" --> Gemini
    AISvc -. "optional personal key" .-> Direct
    UI --> Auth --> Sync
    Sync <--> DB
    Sync <--> PG
    Sync <--> Storage
    Edge --> RPC --> PG
    Auth --> RPC
```

## 2. Reply routing

```mermaid
flowchart TD
    Req["Student sends message"] --> Lang{"Language?"}
    Lang -- "Roman Urdu / Urdu" --> Coach["OfflineStudyCoach (source: offline)"]
    Lang -- "English" --> Online{"Cloud AI allowed and configured?"}
    Online -- "Signed-in session" --> Edge["Supabase Edge Function ai-chat"]
    Online -- "Guest with personal key" --> Direct["Gemini direct"]
    Online -- "None" --> Local
    Edge -- "OK" --> OK1["Reply: Supabase Edge Function"]
    Direct -- "OK" --> OK2["Reply: Gemini"]
    Edge -- "Fail / 429 / 5xx / timeout" --> Local
    Direct -- "Fail / 429 / 5xx / timeout" --> Local
    Edge -- "Safety block" --> Safety["Safety notice (no fallback)"]
    Local["On-device Qwen3 0.6B (English)"] -- "OK" --> OK3["Reply: On-device model"]
    Local -- "Unavailable / fail / timeout" --> Coach
    Coach --> OK4["Reply: On-device coach"]
```

## 3. Study tools and accessibility

- Assistant replies with study sections are parsed deterministically (no invented facts) into flashcards, quiz questions and a mind map, saved to the Study Library and opened in interactive players.
- Notes can be typed or imported from PDF/photo using on-device extractors. Only extracted text is saved.
- All profiles can combine text size, line spacing, letter spacing, reading ruler, focus mode, high contrast, reduced motion, read-aloud and dictation.
- Personal data stays in the encrypted Drift database unless the learner signs in and enables sync or cloud AI.

## 4. Preserved history

The original proposal PDF and midterm execution plan are unchanged. The earlier ASP.NET Core proxy source is preserved in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0` (commit `e425560`). Microsoft Azure is not part of the approved architecture.
