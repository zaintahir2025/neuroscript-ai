// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Models/LessonContracts.cs
//
// Description:
//   Immutable C# record DTOs matching the canonical Lesson JSON Contract and
//   OpenAPI 3.0 proxy specification (`docs/contracts/`).
//
// Key Concepts:
//   - Contract Parity: Mirrors `LessonModel` in Flutter so client and server
//     share a single validated schema (`schemaVersion: 1`).
//   - RFC 7807 Problem Details: `ProblemDetailsDto` standardizes 400/401/413/
//     429/502/503 error payloads without leaking internal stack traces.
// ============================================================================

using System.Text.Json.Serialization;

namespace NeuroScriptProxy.Models;

public record GenerateLessonRequest(
    [property: JsonPropertyName("noteHash")] string NoteHash,
    [property: JsonPropertyName("lines")] List<string> Lines,
    [property: JsonPropertyName("profile")] string Profile,
    [property: JsonPropertyName("mode")] string? Mode,
    [property: JsonPropertyName("clientVersion")] string ClientVersion,
    TutorTurn? Tutor = null
);

public record TutorTurn(string Action, string Message, string[] History, string Question, string Style, string Language)
{
    public bool Valid() =>
        Action is "ask" or "grade" or "hint" &&
        Message is { Length: <= 1000 } && (Action == "hint" || !string.IsNullOrWhiteSpace(Message)) &&
        Question is { Length: <= 1600 } && (Action == "ask" || !string.IsNullOrWhiteSpace(Question)) &&
        History is { Length: <= 6 } && History.All(h => h is { Length: <= 1700 }) &&
        Style is "Plain words" or "Small steps" or "Literal" &&
        Language is "Auto" or "English" or "Roman Urdu" or "Urdu";
}
public record TutorReply(string Text, string Result, int[] SourceLines);

public record HealthResponse(
    [property: JsonPropertyName("status")] string Status,
    [property: JsonPropertyName("timestamp")] DateTime Timestamp,
    [property: JsonPropertyName("provider")] string Provider
);

public record ProblemDetailsDto(
    [property: JsonPropertyName("type")] string Type,
    [property: JsonPropertyName("title")] string Title,
    [property: JsonPropertyName("status")] int Status,
    [property: JsonPropertyName("detail")] string Detail,
    [property: JsonPropertyName("errorCode")] string ErrorCode
);

public record LessonDto(
    [property: JsonPropertyName("schemaVersion")] int SchemaVersion,
    [property: JsonPropertyName("title")] string Title,
    [property: JsonPropertyName("meta")] LessonMetaDto Meta,
    [property: JsonPropertyName("conceptMap")] ConceptMapDto ConceptMap,
    [property: JsonPropertyName("flashcards")] List<FlashcardDto> Flashcards,
    [property: JsonPropertyName("rawNotes")] string? RawNotes = null,
    [property: JsonPropertyName("verificationQuestion")] VerificationQuestionDto? VerificationQuestion = null
);

public record LessonMetaDto(
    [property: JsonPropertyName("profile")] string Profile,
    [property: JsonPropertyName("source")] string Source,
    [property: JsonPropertyName("promptVersion")] string PromptVersion
);

public record ConceptMapDto(
    [property: JsonPropertyName("nodes")] List<ConceptNodeDto> Nodes,
    [property: JsonPropertyName("edges")] List<ConceptEdgeDto> Edges
);

public record ConceptNodeDto(
    [property: JsonPropertyName("id")] string Id,
    [property: JsonPropertyName("label")] string Label,
    [property: JsonPropertyName("sourceLines")] List<int> SourceLines
);

public record ConceptEdgeDto(
    [property: JsonPropertyName("from")] string From,
    [property: JsonPropertyName("to")] string To,
    [property: JsonPropertyName("label")] string Label
);

public record FlashcardDto(
    [property: JsonPropertyName("id")] string Id,
    [property: JsonPropertyName("question")] string Question,
    [property: JsonPropertyName("answer")] string Answer,
    [property: JsonPropertyName("sourceLines")] List<int> SourceLines,
    [property: JsonPropertyName("chunks")] List<string>? Chunks = null
);

public record VerificationQuestionDto(
    [property: JsonPropertyName("question")] string Question,
    [property: JsonPropertyName("sourceLines")] List<int> SourceLines
);
