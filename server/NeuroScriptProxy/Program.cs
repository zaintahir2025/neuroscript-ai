// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Program.cs
//
// Description:
//   ASP.NET Core (.NET 10 LTS) minimal-API proxy gateway for Milestone 3.
//
// Key Concepts:
//   - Constant-Time Auth Guard: Validates `X-Api-Key` using
//     `CryptographicOperations.FixedTimeEquals` to prevent timing side-channels.
//   - Sliding-Window Rate Limiting: Enforces 20 req/min per `X-Install-Id`
//     with `X-RateLimit-*` and `Retry-After` headers.
//   - Payload & Transport Hardening: 256 KB Kestrel body cap, 200-line /
//     25k-char input limits, HTTPS/HSTS, restricted CORS, and RFC 7807 errors.
//   - Zero-Plaintext Audit Logging: Logs only masked install IDs and counts,
//     never raw note transcripts or flashcard contents.
// ============================================================================

using Microsoft.AspNetCore.Mvc;
using System.Security.Cryptography;
using System.Text;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;

var builder = WebApplication.CreateBuilder(args);

// Enforce request body size limits at the Kestrel web server level (256 KB max)
builder.WebHost.ConfigureKestrel(serverOptions =>
{
    serverOptions.Limits.MaxRequestBodySize = 256 * 1024; // 256 KB
});

// Configure CORS with explicitly configured origins (never AllowAnyOrigin)
var allowedOrigins = builder.Configuration.GetSection("AllowedOrigins").Get<string[]>()
    ?? new[] { "https://neuroscript.uet.edu.pk", "http://localhost:3000" };

builder.Services.AddCors(options =>
{
    options.AddPolicy("ConfiguredOrigins", p =>
    {
        p.WithOrigins(allowedOrigins)
         .AllowAnyMethod()
         .AllowAnyHeader()
         .WithExposedHeaders("X-RateLimit-Limit", "X-RateLimit-Remaining", "Retry-After");
    });
});

// Fail startup in production if the proxy client key is missing.
var proxyApiKey = builder.Configuration["NEUROSCRIPT_PROXY_API_KEY"] ?? Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY");

if (builder.Environment.IsProduction())
{
    if (string.IsNullOrWhiteSpace(proxyApiKey))
    {
        throw new InvalidOperationException("Fatal startup failure: NEUROSCRIPT_PROXY_API_KEY configuration or environment variable is missing in production.");
    }

}

// Register dependencies
builder.Services.AddSingleton<RateLimiter>();
var provider = builder.Configuration["LESSON_PROVIDER"] ?? "mock";
if (provider == "gemini")
{
    var key = Environment.GetEnvironmentVariable("GEMINI_API_KEY");
    var model = builder.Configuration["GEMINI_MODEL"];
    if (string.IsNullOrWhiteSpace(key) || key == proxyApiKey ||
        !System.Text.RegularExpressions.Regex.IsMatch(model ?? "", @"\Agemini-[a-zA-Z0-9.-]+\z"))
        throw new InvalidOperationException("Set GEMINI_MODEL and a separate GEMINI_API_KEY.");

    builder.Services.AddHttpClient("Gemini")
        // The generator owns the overall deadline. Keep connect timeouts distinct.
        .ConfigureHttpClient(client => client.Timeout = Timeout.InfiniteTimeSpan)
        .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler
        {
            AllowAutoRedirect = false,
            ConnectTimeout = TimeSpan.FromSeconds(8),
            PooledConnectionLifetime = TimeSpan.FromMinutes(5)
        })
        .RemoveAllLoggers();
    builder.Services.AddTransient<ILessonGenerator>(sp => new GeminiLessonGenerator(
        sp.GetRequiredService<IHttpClientFactory>().CreateClient("Gemini"), key, model!));
}
else if (provider == "mock")
    builder.Services.AddSingleton<ILessonGenerator, MockLessonGenerator>();
else
    throw new InvalidOperationException("Unknown LESSON_PROVIDER.");

var app = builder.Build();

// Add HTTPS redirection + HSTS in production
if (app.Environment.IsProduction())
{
    app.UseHsts();
    app.UseHttpsRedirection();
}

app.UseCors("ConfiguredOrigins");

// 1. Health check endpoint (GET /health)
app.MapGet("/health", (ILessonGenerator generator) =>
{
    return Results.Ok(new HealthResponse(
        Status: "Healthy",
        Timestamp: DateTime.UtcNow,
        Provider: generator.ProviderName
    ));
});

// 2. Lesson generation endpoint (POST /api/v1/lessons/generate)
app.MapPost("/api/v1/lessons/generate", async (
    [FromHeader(Name = "X-Api-Key")] string? apiKey,
    [FromHeader(Name = "X-Install-Id")] string? installId,
    IConfiguration configuration,
    [FromBody] GenerateLessonRequest request,
    RateLimiter rateLimiter,
    ILessonGenerator generator,
    ILogger<Program> logger,
    HttpContext httpContext,
    CancellationToken cancellationToken) =>
{
    var sw = System.Diagnostics.Stopwatch.StartNew();

    // A client key must be provisioned on the server; never accept any non-empty value.
    var configuredApiKey = configuration["NEUROSCRIPT_PROXY_API_KEY"] ?? Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY");
    if (string.IsNullOrWhiteSpace(configuredApiKey))
    {
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Proxy Not Configured",
            Status: 503,
            Detail: "The proxy API key has not been configured on this server.",
            ErrorCode: "PROXY_NOT_CONFIGURED"
        ), statusCode: 503, contentType: "application/problem+json");
    }

    var suppliedKey = Encoding.UTF8.GetBytes(apiKey ?? string.Empty);
    var expectedKey = Encoding.UTF8.GetBytes(configuredApiKey);
    if (!CryptographicOperations.FixedTimeEquals(suppliedKey, expectedKey))
    {
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Unauthorized",
            Status: 401,
            Detail: "The supplied proxy API key is invalid.",
            ErrorCode: "UNAUTHORIZED"
        ), statusCode: 401, contentType: "application/problem+json");
    }

    var effectiveInstallId = string.IsNullOrWhiteSpace(installId)
        ? "anonymous-client"
        : installId.Trim();

    // Check sliding-window rate limit
    var (isAllowed, remaining, retryAfter) = rateLimiter.CheckLimit(effectiveInstallId);
    httpContext.Response.Headers["X-RateLimit-Limit"] = rateLimiter.Limit.ToString();
    httpContext.Response.Headers["X-RateLimit-Remaining"] = remaining.ToString();

    if (!isAllowed)
    {
        httpContext.Response.Headers["Retry-After"] = retryAfter.ToString();
        var maskedId = effectiveInstallId.Length > 8
            ? $"{effectiveInstallId[..4]}...{effectiveInstallId[^4..]}"
            : "****";
        logger.LogWarning("[AUDIT] Rate limit exceeded for InstallId: {InstallId}", maskedId);

        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Rate Limit Exceeded",
            Status: 429,
            Detail: $"Rate limit of {rateLimiter.Limit} requests per minute exceeded. Please retry after {retryAfter} seconds.",
            ErrorCode: "RATE_LIMITED"
        ), statusCode: 429, contentType: "application/problem+json");
    }

    // Validate input body presence and basic structure
    if (request == null || string.IsNullOrWhiteSpace(request.NoteHash) || request.Lines == null || request.Lines.Count == 0 || request.Lines.Any(line => line is null) || request.Lines.All(string.IsNullOrWhiteSpace))
    {
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Invalid Request Payload",
            Status: 400,
            Detail: "Payload must contain noteHash and non-empty lines array.",
            ErrorCode: "INVALID_INPUT"
        ), statusCode: 400, contentType: "application/problem+json");
    }

    // Enforce line count constraint (max 200 lines per submission)
    if (request.Lines.Count > 200)
    {
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Too Many Lines",
            Status: 413,
            Detail: $"Submitted note contains {request.Lines.Count} lines, which exceeds the maximum limit of 200 lines per lesson request.",
            ErrorCode: "LINE_LIMIT_EXCEEDED"
        ), statusCode: 413, contentType: "application/problem+json");
    }

    // Enforce character count constraint (max 25,000 characters per submission)
    var totalChars = request.Lines.Sum(l => l?.Length ?? 0);
    if (totalChars > 25000)
    {
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Content Exceeds Character Limit",
            Status: 413,
            Detail: $"Submitted note contains {totalChars} characters, which exceeds the maximum limit of 25,000 characters per lesson request.",
            ErrorCode: "CHAR_LIMIT_EXCEEDED"
        ), statusCode: 413, contentType: "application/problem+json");
    }

    try
    {
        if (request.Mode == "tutor")
        {
            if (request.Tutor?.Valid() != true)
            {
                return Results.Json(new ProblemDetailsDto(
                    Type: "about:blank",
                    Title: "Invalid Tutor Request",
                    Status: 400,
                    Detail: "The tutor payload is missing or outside the allowed limits.",
                    ErrorCode: "INVALID_INPUT"
                ), statusCode: 400, contentType: "application/problem+json");
            }
            if (generator is not GeminiLessonGenerator tutor)
            {
                return Results.Json(new ProblemDetailsDto(
                    Type: "about:blank",
                    Title: "Tutor Unavailable",
                    Status: 503,
                    Detail: "The tutor requires the Gemini provider.",
                    ErrorCode: "TUTOR_UNAVAILABLE"
                ), statusCode: 503, contentType: "application/problem+json");
            }
            var tutorReply = await tutor.TeachAsync(request, cancellationToken);
            sw.Stop();
            var tutorMaskedId = effectiveInstallId.Length > 8
                ? $"{effectiveInstallId[..4]}...{effectiveInstallId[^4..]}"
                : "****";
            logger.LogInformation(
                "[AUDIT] Method=POST Endpoint=/api/v1/lessons/generate Mode=tutor Action={Action} ClientId={ClientId} Lines={LineCount} Status=200 Latency={ElapsedMs}ms",
                request.Tutor!.Action, tutorMaskedId, request.Lines.Count, sw.ElapsedMilliseconds);
            return Results.Ok(tutorReply);
        }
        var lesson = await generator.GenerateLessonAsync(request, cancellationToken);
        sw.Stop();

        // Privacy-first audit logging: metadata only, never raw notes, titles, or card contents.
        // Identifiers are masked to prevent personal re-identification.
        var maskedInstallId = effectiveInstallId.Length > 8
            ? $"{effectiveInstallId[..4]}...{effectiveInstallId[^4..]}"
            : "****";

        logger.LogInformation(
            "[AUDIT] Method=POST Endpoint=/api/v1/lessons/generate ClientId={ClientId} Profile={Profile} Lines={LineCount} Chars={CharCount} Status=200 Latency={ElapsedMs}ms",
            maskedInstallId, request.Profile, request.Lines.Count, totalChars, sw.ElapsedMilliseconds);

        return Results.Ok(lesson);
    }
    catch (Exception ex)
    {
        sw.Stop();
        logger.LogError("Lesson generation failed: {ErrorType} {UpstreamStatus} {Transport} Inner={Inner} ElapsedMs={ElapsedMs} ClientCancelled={Cancelled}", ex.GetType().Name, (ex as HttpRequestException)?.StatusCode, (ex as HttpRequestException)?.HttpRequestError, ex.InnerException?.GetType().Name, sw.ElapsedMilliseconds, cancellationToken.IsCancellationRequested);

        // Sanitize error detail: never leak raw stack traces or internal exception messages
        return Results.Json(new ProblemDetailsDto(
            Type: "about:blank",
            Title: "Generation Failed",
            Status: 502,
            Detail: "An internal error occurred while generating the study lesson. Please try again later.",
            ErrorCode: "UPSTREAM_ERROR"
        ), statusCode: 502, contentType: "application/problem+json");
    }
});

app.Run();

// Expose Program class for WebApplicationFactory in integration tests
public partial class Program { }
