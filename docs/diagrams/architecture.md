# M1–M3 System Architecture

This diagram describes the current M1–M3 app. Future milestone features are not part of this runtime.

```mermaid
flowchart TB
    subgraph Device["Android / iOS Device"]
        UI["Flutter UI"]
        Camera["Camera and Gallery"]
        Preprocess["Dart Image Preprocessor"]
        OCR["Google ML Kit OCR"]
        DB[("Encrypted Drift Database")]
        Scheduler["5-Box Leitner Scheduler"]
        Map["Interactive Concept Map"]

        Camera --> Preprocess --> OCR --> UI
        UI --> DB
        DB --> Scheduler
        DB --> Map
    end

    subgraph ProxyHost["M3 ASP.NET Core Proxy"]
        API["Rate-Limited API"] --> Mock["Deterministic Mock Lesson Generator"]
    end

    UI -. "M3 proxy client available for integration tests" .-> API
    Mock -. "M3 demonstration response" .-> UI
```

The proxy uses a deterministic mock provider and is not called by the current mobile capture/review flow. The mobile app stores confirmed transcripts locally.
