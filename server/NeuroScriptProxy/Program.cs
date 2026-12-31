// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Program.cs
//
// ASP.NET Core (.NET 10 LTS) minimal-API proxy gateway.
//
// Key Concepts:
//   - Constant-Time Auth Guard: validates X-Api-Key with hashed fixed-time
//     comparison (ProxyGuard) to prevent timing side-channels.
//   - Sliding-Window Rate Limiting: per-install and per-network limits.
//   - Payload & Transport Hardening: 256 KB body cap, input limits, HTTPS/HSTS,
//     restricted CORS, security headers and RFC 7807 errors.
//   - Zero-Plaintext Audit Logging: masked install IDs and metadata only.
// ============================================================================

using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Http.Timeouts;
using NeuroScriptProxy.Endpoints;
using NeuroScriptProxy.Http;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Security;
using NeuroScriptProxy.Services;

var builder = WebApplication.CreateBuilder(args);

// Enforce request body size limits at the Kestrel level (256 KB max) and do
// not advertise the server software in responses.
builder.WebHost.ConfigureKestrel(serverOptions =>
{
    serverOptions.Limits.MaxRequestBodySize = 256 * 1024;
    serverOptions.AddServerHeader = false;
});

// Configure CORS with explicitly configured origins (never AllowAnyOrigin).
var allowedOrigins = builder.Configuration.GetSection("AllowedOrigins").Get<string[]>()
    ?? new[] { "https://neuroscript.uet.edu.pk", "http://localhost:3000" };

builder.Services.AddCors(options =>
{
    options.AddPolicy("ConfiguredOrigins", p =>
    {
        p.WithOrigins(allowedOrigins)
         .AllowAnyMethod()
         .AllowAnyHeader()
         .WithExposedHeaders("X-RateLimit-Limit", "X-RateLimit-Remaining", "Retry-After", "X-Correlation-ID");
    });
});

// Fail startup in production if the proxy client key is missing.
var proxyApiKey = ProxyGuard.ResolveConfiguredKey(builder.Configuration);
if (builder.Environment.IsProduction() && proxyApiKey is null)
{
    throw new InvalidOperationException(
        "Fatal startup failure: NEUROSCRIPT_PROXY_API_KEY configuration or environment variable is missing in production.");
}

// Bound slow requests below the upstream deadlines.
builder.Services.AddRequestTimeouts(options =>
{
    options.DefaultPolicy = new RequestTimeoutPolicy { Timeout = TimeSpan.FromSeconds(60) };
});

// Register dependencies.
builder.Services.AddSingleton<RateLimiter>();
builder.Services.AddSingleton<GlobalRateLimiter>();

var provider = builder.Configuration["LESSON_PROVIDER"] ?? "mock";
if (provider == "gemini")
{
    var key = Environment.GetEnvironmentVariable("GEMINI_API_KEY");
    var model = builder.Configuration["GEMINI_MODEL"] ?? "gemini-3.5-flash-lite";
    if (string.IsNullOrWhiteSpace(key) || key == proxyApiKey ||
        !Regex.IsMatch(model, @"\Agemini-[a-zA-Z0-9.-]+\z"))
        throw new InvalidOperationException("Set a valid GEMINI_MODEL and a separate GEMINI_API_KEY.");

    builder.Services.AddHttpClient("Gemini")
        // The generators own the overall deadlines. Keep connect timeouts distinct.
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
    builder.Services.AddTransient<IChatGenerator>(sp => new GeminiChatService(
        sp.GetRequiredService<IHttpClientFactory>().CreateClient("Gemini"), key, model!));
}
else if (provider == "mock")
{
    builder.Services.AddSingleton<ILessonGenerator, MockLessonGenerator>();
    builder.Services.AddSingleton<IChatGenerator, MockChatService>();
}
else
{
    throw new InvalidOperationException("Unknown LESSON_PROVIDER.");
}

var app = builder.Build();

// Correlation ID and security headers for every response, including errors.
app.Use(async (context, next) =>
{
    var supplied = context.Request.Headers["X-Correlation-ID"].FirstOrDefault();
    var correlationId = !string.IsNullOrWhiteSpace(supplied) &&
                       supplied.Length <= 64 &&
                       Regex.IsMatch(supplied, @"\A[A-Za-z0-9._-]+\z")
        ? supplied
        : context.TraceIdentifier;
    context.Items["CorrelationId"] = correlationId;
    context.Response.Headers["X-Correlation-ID"] = correlationId;

    context.Response.Headers["X-Content-Type-Options"] = "nosniff";
    context.Response.Headers["X-Frame-Options"] = "DENY";
    context.Response.Headers["Referrer-Policy"] = "no-referrer";
    context.Response.Headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()";
    context.Response.Headers["Cache-Control"] = "no-store";

    // Reject declared oversized bodies before model binding, including hosts
    // where the Kestrel limit is not active (for example the test host).
    if (context.Request.ContentLength is > 256 * 1024)
    {
        await Results.Json(new ProblemDetailsDto(
            "about:blank", "Payload Too Large", 413,
            "The request body is too large.", "PAYLOAD_TOO_LARGE"),
            statusCode: 413, contentType: "application/problem+json").ExecuteAsync(context);
        return;
    }

    await next();
});

// Convert unhandled binding, timeout and server errors to RFC 7807 responses
// without exposing stack traces or internal exception messages.
app.UseExceptionHandler(errorApp =>
{
    errorApp.Run(async context =>
    {
        var feature = context.Features.Get<IExceptionHandlerFeature>();
        var error = feature?.Error;
        var (status, title, detail, code) = error switch
        {
            BadHttpRequestException { StatusCode: 413 } =>
                (413, "Payload Too Large", "The request body is too large.", "PAYLOAD_TOO_LARGE"),
            BadHttpRequestException =>
                (400, "Invalid Request Payload", "The request body is missing or malformed.", "INVALID_INPUT"),
            OperationCanceledException =>
                (504, "Request Timeout", "The request timed out. Please try again.", "UPSTREAM_TIMEOUT"),
            _ =>
                (500, "Internal Server Error", "An internal error occurred.", "INTERNAL_ERROR")
        };
        await Results.Json(
            new ProblemDetailsDto("about:blank", title, status, detail, code),
            statusCode: status, contentType: "application/problem+json").ExecuteAsync(context);
    });
});

// Add HTTPS redirection + HSTS in production.
if (app.Environment.IsProduction())
{
    app.UseHsts();
    app.UseHttpsRedirection();
}

app.UseCors("ConfiguredOrigins");
app.UseRequestTimeouts();

app.MapHealthEndpoints();
app.MapLessonEndpoints();
app.MapChatEndpoints();

app.Run();

// Expose Program class for WebApplicationFactory in integration tests.
public partial class Program { }
