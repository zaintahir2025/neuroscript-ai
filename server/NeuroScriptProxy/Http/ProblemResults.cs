// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Http/ProblemResults.cs
//
// RFC 7807 problem responses shared by every endpoint and the error middleware.
// ============================================================================

using NeuroScriptProxy.Models;

namespace NeuroScriptProxy.Http;

public static class ProblemResults
{
    public static IResult Create(int status, string title, string detail, string errorCode) =>
        Results.Json(
            new ProblemDetailsDto("about:blank", title, status, detail, errorCode),
            statusCode: status,
            contentType: "application/problem+json");

    public static IResult Unauthorized() =>
        Create(401, "Unauthorized", "The supplied proxy API key is invalid.", "UNAUTHORIZED");

    public static IResult NotConfigured() =>
        Create(503, "Proxy Not Configured",
            "The proxy API key has not been configured on this server.",
            "PROXY_NOT_CONFIGURED");

    public static IResult Invalid(string detail) =>
        Create(400, "Invalid Request Payload", detail, "INVALID_INPUT");

    public static IResult RateLimited(string detail) =>
        Create(429, "Rate Limit Exceeded", detail, "RATE_LIMITED");
}
