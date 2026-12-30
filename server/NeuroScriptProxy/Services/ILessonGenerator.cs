// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Services/ILessonGenerator.cs
//
// Description:
//   Dependency-injection abstraction for study lesson synthesis providers.
//
// Key Concepts:
//   - Strategy / Provider Seam: Decouples the HTTP endpoint from the concrete
//     lesson generator (`MockLessonGenerator` in Milestone 3).
// ============================================================================

using NeuroScriptProxy.Models;

namespace NeuroScriptProxy.Services;

public interface ILessonGenerator
{
    string ProviderName { get; }
    Task<LessonDto> GenerateLessonAsync(GenerateLessonRequest request, CancellationToken cancellationToken = default);
}

/// <summary>
/// Safe upstream failure that the endpoint can return without exposing internals.
/// </summary>
public sealed class UpstreamException(string errorCode, string detail, int statusCode, int? retryAfterSeconds = null)
    : Exception(errorCode)
{
    public string ErrorCode { get; } = errorCode;
    public string SafeDetail { get; } = detail;
    public int StatusCode { get; } = statusCode;
    public int? RetryAfterSeconds { get; } = retryAfterSeconds;
}
