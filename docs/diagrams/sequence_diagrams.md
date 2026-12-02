# M1–M3 Sequence Diagrams

## Camera Capture and OCR Review

```mermaid
sequenceDiagram
    autonumber
    actor Learner
    participant App as Flutter App
    participant Preprocessor as Dart Isolate
    participant OCR as Google ML Kit
    participant DB as Encrypted Drift Database

    Learner->>App: Capture or select up to five pages
    App->>Preprocessor: Preprocess image bytes
    Preprocessor-->>App: Return processed image
    App->>OCR: Recognize text on-device
    OCR-->>App: Return recognized lines
    App->>Learner: Show numbered editable transcript
    Learner->>App: Correct and confirm transcript
    App->>DB: Save note transcript and hash
    App->>DB: Save confirmed transcript and document hash
```

The ASP.NET Core M3 proxy is exercised separately by its API tests and returns deterministic mock data. The M1–M3 mobile flow does not request generated lessons.
