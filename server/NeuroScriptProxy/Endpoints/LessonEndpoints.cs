// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Endpoints/LessonEndpoints.cs
//
// Lesson generation and tutor endpoint. Validation, auth, rate limiting and
// audit logging live here; provider details stay behind ILessonGenerator.
// ============================================================================

using System.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using NeuroScriptProxy.Http;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Security;
using NeuroScriptProxy.Services;

namespace NeuroScriptProxy.Endpoints;

public static class LessonEndpoints
{
    public static void MapLessonEndpoints(this WebApplication app)
    {
        app.MapPost("/api/v1/lessons/generate", HandleGenerateAsync);
    }

    private static async Task<IResult> HandleGenerateAsync(
        [FromHeader(Name = "X-Api-Key")] string? apiKey,
        [FromHeader(Name = "X-Install-Id")] string? installId,
        IConfiguration configuration,
        [FromBody] GenerateLessonRequest request,
        RateLimiter rateLimiter,
        GlobalRateLimiter globalRateLimiter,
        ILessonGenerator generator,
        ILogger<Program> logger,
        HttpContext httpContext,
        CancellationToken cancellationToken)
    {
        var sw = Stopwatch.StartNew();

        var configuredApiKey = ProxyGuard.ResolveConfiguredKey(configuration);
        if (configuredApiKey is null)
            return ProblemResults.NotConfigured();

        if (!ProxyGuard.Matches(apiKey, configuredApiKey))
            return ProblemResults.Unauthorized();

        // Per-network limit: rotating X-Install-Id cannot bypass the quota.
        var clientAddress = httpContext.Connection.RemoteIpAddress;
        if (clientAddress is { IsIPv4MappedToIPv6: true })
            clientAddress = clientAddress.MapToIPv4();
        var (networkAllowed, _, networkRetryAfter) =
            globalRateLimiter.CheckLimit(clientAddress?.ToString() ?? "unknown");
        if (!networkAllowed)
        {
            httpContext.Response.Headers["Retry-After"] = networkRetryAfter.ToString();
            logger.LogWarning("[AUDIT] Network rate limit exceeded");
            return ProblemResults.RateLimited(
                "Too many requests from this network. Please retry shortly.");
        }

        var effectiveInstallId = ProxyGuard.NormalizeInstallId(installId);

        var (isAllowed, remaining, retryAfter) = rateLimiter.CheckLimit(effectiveInstallId);
        httpContext.Response.Headers["X-RateLimit-Limit"] = rateLimiter.Limit.ToString();
        httpContext.Response.Headers["X-RateLimit-Remaining"] = remaining.ToString();

        if (!isAllowed)
        {
            httpContext.Response.Headers["Retry-After"] = retryAfter.ToString();
            logger.LogWarning("[AUDIT] Rate limit exceeded for InstallId: {InstallId}",
                ProxyGuard.MaskInstallId(effectiveInstallId));
            return ProblemResults.RateLimited(
                $"Rate limit of {rateLimiter.Limit} requests per minute exceeded. Please retry after {retryAfter} seconds.");
        }

        if (request == null ||
            string.IsNullOrWhiteSpace(request.NoteHash) ||
            request.Lines == null ||
            request.Lines.Count == 0 ||
            request.Lines.Any(line => line is null) ||
            request.Lines.All(string.IsNullOrWhiteSpace))
        {
            return ProblemResults.Invalid(
                "Payload must contain noteHash and non-empty lines array.");
        }

        if (request.Lines.Count > 200)
        {
            return ProblemResults.Create(
                413,
                "Too Many Lines",
                $"Submitted note contains {request.Lines.Count} lines, which exceeds the maximum limit of 200 lines per lesson request.",
                "LINE_LIMIT_EXCEEDED");
        }

        var totalChars = request.Lines.Sum(l => l?.Length ?? 0);
        if (totalChars > 25000)
        {
            return ProblemResults.Create(
                413,
                "Content Exceeds Character Limit",
                $"Submitted note contains {totalChars} characters, which exceeds the maximum limit of 25,000 characters per lesson request.",
                "CHAR_LIMIT_EXCEEDED");
        }

        try
        {
            if (request.Mode == "tutor")
            {
                if (request.Tutor?.Valid() != true)
                    return ProblemResults.Invalid(
                        "The tutor payload is missing or outside the allowed limits.");

                if (generator is not GeminiLessonGenerator tutor)
                {
                    return ProblemResults.Create(
                        503,
                        "Tutor Unavailable",
                        "The tutor requires the Gemini provider.",
                        "TUTOR_UNAVAILABLE");
                }

                var tutorReply = await tutor.TeachAsync(request, cancellationToken);
                sw.Stop();
                logger.LogInformation(
                    "[AUDIT] Method=POST Endpoint=/api/v1/lessons/generate Mode=tutor Action={Action} ClientId={ClientId} Lines={LineCount} Status=200 Latency={ElapsedMs}ms",
                    request.Tutor!.Action,
                    ProxyGuard.MaskInstallId(effectiveInstallId),
                    request.Lines.Count,
                    sw.ElapsedMilliseconds);
                return Results.Ok(tutorReply);
            }

            var lesson = await generator.GenerateLessonAsync(request, cancellationToken);
            sw.Stop();

            // Privacy-first audit logging: metadata only, never raw notes, titles or card contents.
            logger.LogInformation(
                "[AUDIT] Method=POST Endpoint=/api/v1/lessons/generate ClientId={ClientId} Profile={Profile} Lines={LineCount} Chars={CharCount} Status=200 Latency={ElapsedMs}ms",
                ProxyGuard.MaskInstallId(effectiveInstallId),
                request.Profile,
                request.Lines.Count,
                totalChars,
                sw.ElapsedMilliseconds);

            return Results.Ok(lesson);
        }
        catch (UpstreamException ex)
        {
            sw.Stop();
            logger.LogWarning(
                "Lesson generation upstream error: {ErrorCode} Status={Status} ElapsedMs={ElapsedMs}",
                ex.ErrorCode, ex.StatusCode, sw.ElapsedMilliseconds);
            if (ex.RetryAfterSeconds is { } retryAfterSeconds)
                httpContext.Response.Headers["Retry-After"] = retryAfterSeconds.ToString();
            var title = ex.ErrorCode switch
            {
                "RATE_LIMITED" => "Rate Limit Exceeded",
                "CONTENT_BLOCKED" => "Content Blocked",
                "UPSTREAM_AUTH" => "AI Provider Authentication Failed",
                "MODEL_NOT_FOUND" => "AI Model Not Available",
                "INVALID_REQUEST" => "Invalid AI Request",
                "UPSTREAM_TIMEOUT" => "Upstream Timeout",
                _ => "Generation Failed"
            };
            return ProblemResults.Create(
                ex.StatusCode,
                title,
                ex.SafeDetail,
                ex.ErrorCode);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            sw.Stop();
            logger.LogWarning("Lesson generation upstream timeout after {ElapsedMs}ms", sw.ElapsedMilliseconds);
            return ProblemResults.Create(
                504,
                "Upstream Timeout",
                "The AI service did not respond in time. Please try again.",
                "UPSTREAM_TIMEOUT");
        }
        catch (OperationCanceledException)
        {
            sw.Stop();
            logger.LogInformation("Lesson generation cancelled by client after {ElapsedMs}ms", sw.ElapsedMilliseconds);
            return Results.StatusCode(499);
        }
        catch (Exception ex)
        {
            sw.Stop();
            logger.LogError(
                "Lesson generation failed: {ErrorType} {UpstreamStatus} {Transport} Inner={Inner} ElapsedMs={ElapsedMs}",
                ex.GetType().Name,
                (ex as HttpRequestException)?.StatusCode,
                (ex as HttpRequestException)?.HttpRequestError,
                ex.InnerException?.GetType().Name,
                sw.ElapsedMilliseconds);

            // Sanitize error detail: never leak raw stack traces or internal exception messages.
            return ProblemResults.Create(
                502,
                "Generation Failed",
                "An internal error occurred while generating the study lesson. Please try again later.",
                "UPSTREAM_ERROR");
        }
    }
}
