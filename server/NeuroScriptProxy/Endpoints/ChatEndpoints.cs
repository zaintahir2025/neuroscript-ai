// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Endpoints/ChatEndpoints.cs
//
// Chat endpoint for POST /api/v1/chat. It uses the same auth, per-install and
// per-network rate limits, input checks and audit logging as lesson generation.
// ============================================================================

using System.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using NeuroScriptProxy.Http;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Security;
using NeuroScriptProxy.Services;

namespace NeuroScriptProxy.Endpoints;

public static class ChatEndpoints
{
    public static void MapChatEndpoints(this WebApplication app)
    {
        app.MapPost("/api/v1/chat", HandleChatAsync);
    }

    private static async Task<IResult> HandleChatAsync(
        [FromHeader(Name = "X-Api-Key")] string? apiKey,
        [FromHeader(Name = "X-Install-Id")] string? installId,
        IConfiguration configuration,
        [FromBody] ChatRequest request,
        RateLimiter rateLimiter,
        GlobalRateLimiter globalRateLimiter,
        IChatGenerator chat,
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

        var clientAddress = httpContext.Connection.RemoteIpAddress;
        if (clientAddress is { IsIPv4MappedToIPv6: true })
            clientAddress = clientAddress.MapToIPv4();
        var (networkAllowed, _, networkRetryAfter) =
            globalRateLimiter.CheckLimit(clientAddress?.ToString() ?? "unknown");
        if (!networkAllowed)
        {
            httpContext.Response.Headers["Retry-After"] = networkRetryAfter.ToString();
            logger.LogWarning("[AUDIT] Network rate limit exceeded on chat");
            return ProblemResults.RateLimited(
                "Too many requests from this network. Please retry shortly.");
        }

        var clientId = ProxyGuard.NormalizeInstallId(installId);
        var (allowed, remaining, retryAfter) = rateLimiter.CheckLimit(clientId);
        httpContext.Response.Headers["X-RateLimit-Limit"] = rateLimiter.Limit.ToString();
        httpContext.Response.Headers["X-RateLimit-Remaining"] = remaining.ToString();
        if (!allowed)
        {
            httpContext.Response.Headers["Retry-After"] = retryAfter.ToString();
            logger.LogWarning("[AUDIT] Chat rate limit exceeded for InstallId: {InstallId}",
                ProxyGuard.MaskInstallId(clientId));
            return ProblemResults.RateLimited(
                $"Rate limit of {rateLimiter.Limit} requests per minute exceeded. Please retry after {retryAfter} seconds.");
        }

        if (request == null)
            return ProblemResults.Invalid("Invalid chat payload.");
        if (!request.Valid(out var reason))
            return ProblemResults.Invalid(
                string.IsNullOrEmpty(reason) ? "Invalid chat payload." : reason);

        try
        {
            var reply = await chat.ReplyAsync(request, cancellationToken);
            sw.Stop();
            logger.LogInformation(
                "[AUDIT] Method=POST Endpoint=/api/v1/chat ClientId={ClientId} Messages={Count} Profile={Profile} Status=200 Latency={ElapsedMs}ms Provider={Provider}",
                ProxyGuard.MaskInstallId(clientId),
                request.Messages.Count,
                request.Profile ?? "default",
                sw.ElapsedMilliseconds,
                reply.Provider);
            return Results.Ok(reply);
        }
        catch (UpstreamException ex)
        {
            sw.Stop();
            logger.LogWarning(
                "Chat upstream error: {ErrorCode} Status={Status} ElapsedMs={ElapsedMs}",
                ex.ErrorCode, ex.StatusCode, sw.ElapsedMilliseconds);
            if (ex.RetryAfterSeconds is { } retry)
                httpContext.Response.Headers["Retry-After"] = retry.ToString();
            var title = ex.ErrorCode switch
            {
                "RATE_LIMITED" => "Rate Limit Exceeded",
                "CONTENT_BLOCKED" => "Content Blocked",
                "UPSTREAM_TIMEOUT" => "Upstream Timeout",
                "UPSTREAM_AUTH" => "AI Provider Authentication Failed",
                "MODEL_NOT_FOUND" => "AI Model Not Available",
                "INVALID_REQUEST" => "Invalid AI Request",
                _ => "Chat Failed"
            };
            return ProblemResults.Create(ex.StatusCode, title, ex.SafeDetail, ex.ErrorCode);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            sw.Stop();
            logger.LogWarning("Chat upstream timeout after {ElapsedMs}ms", sw.ElapsedMilliseconds);
            return ProblemResults.Create(
                504,
                "Upstream Timeout",
                "The AI service did not respond in time. Please try again.",
                "UPSTREAM_TIMEOUT");
        }
        catch (OperationCanceledException)
        {
            sw.Stop();
            logger.LogInformation("Chat request cancelled by client after {ElapsedMs}ms", sw.ElapsedMilliseconds);
            return Results.StatusCode(499);
        }
        catch (Exception ex)
        {
            sw.Stop();
            logger.LogError(
                "Chat request failed: {ErrorType} {UpstreamStatus} {Transport} Inner={Inner} ElapsedMs={ElapsedMs}",
                ex.GetType().Name,
                (ex as HttpRequestException)?.StatusCode,
                (ex as HttpRequestException)?.HttpRequestError,
                ex.InnerException?.GetType().Name,
                sw.ElapsedMilliseconds);
            return ProblemResults.Create(
                502,
                "Chat Failed",
                "The study assistant could not answer. Please try again.",
                "UPSTREAM_ERROR");
        }
    }
}
