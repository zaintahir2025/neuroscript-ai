# Sequence Diagrams

Date: 2026-12-31. Version 0.8.0. Approved cloud backend: Supabase (ADR-007). The old ASP.NET Core proxy sequence was removed from `main` and exists only in branch `archive/aspnet-core` / tag `archive-aspnet-core-0.7.0`.

## 1. Chat reply (signed-in user, cloud AI on)

```mermaid
sequenceDiagram
  actor Student
  participant UI as Flutter Chat UI
  participant AISvc as AiChatService
  participant Edge as Supabase Edge Function ai-chat
  participant DB as Postgres rate limit
  participant Gemini as Gemini API

  Student->>UI: Send message or note text
  UI->>AISvc: send(history, style, language)
  AISvc->>Edge: POST /functions/v1/ai-chat<br/>Authorization: Bearer session JWT<br/>apikey: publishable key
  Edge->>Edge: Verify JWT (getUser), validate size/shape
  Edge->>DB: RPC consume_ai_rate_limit()
  DB-->>Edge: true / false
  alt limit reached
    Edge-->>AISvc: 429 RATE_LIMITED
    AISvc-->>UI: Fallback (Qwen or coach) with notice
  else allowed
    Edge->>Gemini: generateContent (server GEMINI_API_KEY)
    alt success
      Gemini-->>Edge: candidate text
      Edge-->>AISvc: 200 {reply}
      AISvc-->>UI: Reply labeled "Supabase Edge Function"
    else safety block
      Edge-->>AISvc: 400 CONTENT_BLOCKED
      AISvc-->>UI: Safety notice (no fallback)
    else upstream failure/timeout
      Edge-->>AISvc: 5xx errorCode
      AISvc-->>UI: Fallback (Qwen English or coach) with notice
    end
  end
  UI->>UI: Save message in encrypted Drift DB (owner-scoped)
```

## 2. Fallback chain (no cloud or cloud failure)

```mermaid
sequenceDiagram
  actor Student
  participant UI as Chat UI
  participant AISvc as AiChatService
  participant Qwen as On-device Qwen3 0.6B
  participant Coach as OfflineStudyCoach

  Student->>UI: Send message
  UI->>AISvc: send(...)
  alt English and model downloaded/verified
    AISvc->>Qwen: generate (4 min timeout)
    alt success
      Qwen-->>AISvc: reply
    else fail/timeout
      AISvc->>Coach: deterministic answer
      Coach-->>AISvc: reply
    end
  else Roman Urdu / Urdu or no local model
    AISvc->>Coach: deterministic answer
    Coach-->>AISvc: reply
  end
  AISvc-->>UI: Reply with honest source label and notice
```

## 3. Sign in and sync

```mermaid
sequenceDiagram
  actor Student
  participant UI as Flutter App
  participant Auth as Supabase Auth
  participant Sync as SyncService
  participant DB as Encrypted Drift DB
  participant PG as Supabase Postgres (RLS)

  Student->>UI: Sign in with email and password
  UI->>Auth: signInWithPassword
  Auth-->>UI: Session (access token)
  UI->>Sync: sync()
  Sync->>PG: Pull owned rows (updated_at)
  Sync->>DB: Merge newer rows (last-write-wins)
  Sync->>PG: Push local changes (owner filter, RLS)
  Sync-->>UI: Done / offline queued by owner id
```

## 4. Account deletion

```mermaid
sequenceDiagram
  actor Student
  participant UI as Profile Screen
  participant Auth as Supabase Auth
  participant RPC as delete_my_account()
  participant DB as Local Drift DB

  Student->>UI: Confirm delete account
  UI->>RPC: rpc('delete_my_account') with session JWT
  RPC->>RPC: Check auth.uid(), remove avatar objects, delete auth user (cascade)
  RPC-->>UI: Success / error
  UI->>DB: Clear local rows for this owner id
  UI->>Auth: Sign out
```

Deployment, live Edge Function calls and hosted migrations are NOT DONE YET (see `DEPLOYMENT_GUIDE.md`).
