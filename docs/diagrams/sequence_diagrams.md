# M1–M3 Sequence Diagrams

## On-device scan and transcript save

```mermaid
sequenceDiagram
  autonumber
  actor Learner
  participant Capture as CaptureScreen
  participant Preprocess as ImagePreprocessor
  participant OCR as OcrService / ML Kit
  participant Review as OcrReviewScreen
  participant Hash as DocumentHash
  participant NoteRepo as AppNoteRepository
  participant DB as Encrypted Drift database

  Learner->>Capture: Capture or select up to five pages
  Capture->>Preprocess: Process image bytes in compute isolate
  Preprocess-->>Capture: Return processed bytes
  Capture->>OCR: Recognize text on-device
  OCR-->>Review: Return ordered numbered lines
  Learner->>Review: Edit and confirm transcript
  Review->>Hash: Normalize and hash transcript
  Review->>NoteRepo: Look up duplicate hash
  alt Transcript is new
    NoteRepo->>DB: Save transcript and hash
  else Transcript already exists
    NoteRepo-->>Review: Return existing note match
  end
```

The flow ends at the local transcript. It does not call the proxy or create a lesson/card set.

## Standalone proxy request

```mermaid
sequenceDiagram
  autonumber
  participant Caller as API caller or test
  participant API as ASP.NET Core proxy
  participant Limiter as In-memory RateLimiter
  participant Mock as MockLessonGenerator

  Caller->>API: GET /health
  API-->>Caller: Health and provider name
  Caller->>API: POST /api/v1/lessons/generate + API key + install ID
  API->>API: Check API key and payload limits
  API->>Limiter: Check rolling request window
  alt Request rejected
    API-->>Caller: Structured 4xx/429 response
  else Request accepted
    API->>Mock: Generate deterministic mock lesson JSON
    Mock-->>API: Lesson contract response
    API-->>Caller: JSON response
  end
```

This proxy path can be exercised independently. The current mobile capture/review screens do not call it.
