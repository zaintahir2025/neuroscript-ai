# M1–M3 System Architecture

This diagram describes the functionality included in the current app. Future milestone features are not part of the M1–M3 runtime.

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

The current proxy does not call a cloud AI provider. The mobile OCR flow stores the confirmed transcript locally and does not request a study lesson. The mock endpoint remains available for proxy integration tests.
