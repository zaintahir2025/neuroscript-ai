# System Architecture (0.8.0, approved Supabase backend)

This diagram describes the current 0.8.0 app and the supervisor-approved Supabase cloud backend (ADR-007). The ASP.NET Core proxy and Azure are no longer part of the active architecture; the old source is kept in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0`.

```mermaid
flowchart TB
    subgraph Device["Android / iOS Device"]
        UI["Flutter UI<br/>Home · AI Chat · Study Library · Profile"]
        Auth["Supabase Auth session"]
        Sync["SyncService<br/>pull before push"]
        AISvc["AiChatService<br/>routing, retries, circuit breaker"]
        LocalDB[("Encrypted Drift DB<br/>owner-scoped")]
        Qwen["On-device Qwen3 0.6B<br/>English only"]
        Coach["OfflineStudyCoach<br/>English · Roman Urdu · Urdu"]
        OCR["ML Kit OCR + PDF text"]
        TTS["Read aloud / Dictation"]

        UI --> LocalDB
        UI --> OCR
        OCR --> LocalDB
        UI --> TTS
        UI --> AISvc
        AISvc --> Qwen
        AISvc --> Coach
        Auth --> Sync
        Sync <--> LocalDB
    end

    subgraph Supabase["Supabase project tzkcgkdfykhhwvenfemc (approved cloud backend)"]
        AuthSvc["Supabase Auth<br/>email/password, reset, email change"]
        Edge["Edge Function: ai-chat (Deno)<br/>JWT check · input limits · rate limit · safety mapping"]
        RLS[("Postgres with RLS<br/>profiles, preferences, notes,<br/>study_sets, chats, messages, ai_rate_limits")]
        Storage[("Private Storage<br/>profile-avatars")]
        RPC["consume_ai_rate_limit()<br/>delete_my_account()"]

        Edge --> RPC
        RPC --> RLS
    end

    Gemini["Google Gemini API<br/>server key only"]
    DirectGemini["Google Gemini API<br/>optional personal key<br/>(direct, eligible testing)"]

    Auth --> AuthSvc
    Sync <--> RLS
    Sync <--> Storage
    AISvc -- "HTTPS + session Bearer token<br/>(signed-in users)" --> Edge
    Edge -- "GEMINI_API_KEY secret" --> Gemini
    AISvc -. "optional personal key" .-> DirectGemini
```

## Notes

- The Edge Function never receives disability labels. It receives message turns, a study-style instruction and a language code.
- Guests do not call the Edge Function. They use the downloaded on-device Qwen model (English) or the rule-based coach, or may use their own Gemini key.
- Cloud is optional. Personal API keys and Qwen model files never leave the device.
- Hosted migrations and Edge Function deployment are NOT DONE YET; live cloud flows are NOT TESTED YET.
