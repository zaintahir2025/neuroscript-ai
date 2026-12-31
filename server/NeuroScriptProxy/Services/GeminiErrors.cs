// Shared mapping from Gemini HTTP failures to safe, actionable proxy errors.
// Raw upstream bodies are never returned to the client or written to logs.
using System.Net;

namespace NeuroScriptProxy.Services;

public static class GeminiErrors
{
    public static async Task<UpstreamException> MapAsync(
        HttpResponseMessage response,
        CancellationToken cancellationToken = default)
    {
        var status = (int)response.StatusCode;
        string body;
        try
        {
            body = await response.Content.ReadAsStringAsync(cancellationToken);
        }
        catch
        {
            body = "";
        }
        var lower = body.ToLowerInvariant();
        var retryAfter = RetryAfterSeconds(response);

        if (status == 400 && (lower.Contains("api key") || lower.Contains("api_key")))
            return new UpstreamException(
                "UPSTREAM_AUTH",
                "Gemini rejected the server API key. Check server configuration.",
                502);

        if (status is 401 or 403)
            return new UpstreamException(
                "UPSTREAM_AUTH",
                "Gemini rejected the server API key or it lacks permission.",
                502);

        if (status == 404)
            return new UpstreamException(
                "MODEL_NOT_FOUND",
                "The configured Gemini model is not available. Check GEMINI_MODEL.",
                502);

        if (status == 400)
            return new UpstreamException(
                "INVALID_REQUEST",
                "Gemini rejected the request as invalid. Check the input and prompt.",
                502);

        if (status == 429)
            return new UpstreamException(
                "RATE_LIMITED",
                "The AI service is busy or its quota is reached. Please try again shortly.",
                429,
                retryAfter ?? 30);

        if (status == 503)
            return new UpstreamException(
                "RATE_LIMITED",
                "The AI service is busy. Please try again shortly.",
                503,
                retryAfter ?? 20);

        if (status == 408)
            return new UpstreamException(
                "UPSTREAM_TIMEOUT",
                "The AI service did not respond in time. Please try again.",
                504);

        if (status >= 500)
            return new UpstreamException(
                "UPSTREAM_ERROR",
                "The AI service is unavailable. Please try again.",
                502,
                retryAfter);

        return new UpstreamException(
            "UPSTREAM_ERROR",
            "The AI service could not answer. Please try again.",
            502);
    }

    public static bool IsSafetyFinishReason(string? reason) =>
        reason is "SAFETY" or "RECITATION" or "BLOCKLIST" or "PROHIBITED_CONTENT"
            or "SPII" or "IMAGE_SAFETY";

    public static int? RetryAfterSeconds(HttpResponseMessage response)
    {
        if (response.Headers.RetryAfter?.Delta is { } delta)
            return Math.Max(1, (int)Math.Ceiling(delta.TotalSeconds));
        if (response.Headers.RetryAfter?.Date is { } date)
            return Math.Max(1, (int)Math.Ceiling((date - DateTimeOffset.UtcNow).TotalSeconds));
        if (response.Headers.TryGetValues("Retry-After", out var values))
        {
            foreach (var raw in values)
            {
                if (int.TryParse(raw.Trim(), out var seconds) && seconds > 0)
                    return seconds;
            }
        }
        return null;
    }
}
