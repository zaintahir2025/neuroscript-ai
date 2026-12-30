// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Services/RateLimiter.cs
//
// Description:
//   In-memory per-device sliding-window rate limiter for the proxy gateway.
//
// Key Concepts:
//   - Thread-Safe Sliding Window: Uses `ConcurrentDictionary` with per-key
//     locking to prune timestamps older than 60 seconds and prevent boundary bursts.
//   - Exact `Retry-After` Calculation: Computes remaining seconds until the
//     oldest in-window request expires.
// ============================================================================

using System.Collections.Concurrent;
using Microsoft.Extensions.Configuration;

namespace NeuroScriptProxy.Services;

/// <summary>
/// Thread-safe sliding-window rate limiter per installation ID.
/// Tracks request timestamps across a 60-second rolling sliding window,
/// preventing burst gaming at minute boundaries while returning precise
/// Retry-After headers compliant with RFC 6585 and RFC 7231.
/// </summary>
public class RateLimiter
{
    private readonly int _limitPerMinute;
    private readonly TimeSpan _windowDuration;
    private readonly ConcurrentDictionary<string, List<DateTime>> _requests = new();

    public RateLimiter(int limitPerMinute = 20, TimeSpan? windowDuration = null)
    {
        _limitPerMinute = limitPerMinute;
        _windowDuration = windowDuration ?? TimeSpan.FromMinutes(1);
    }

    /// <summary>
    /// Checks whether a request from the given installId is allowed within the sliding window.
    /// </summary>
    /// <param name="installId">Hardware/secure-storage backed unique device installation UUID.</param>
    /// <returns>Tuple of (isAllowed, remainingQuota, retryAfterSeconds)</returns>
    public (bool isAllowed, int remaining, int retryAfterSeconds) CheckLimit(string installId)
    {
        var now = DateTime.UtcNow;
        var windowStart = now - _windowDuration;

        // Bound memory growth if many distinct install IDs are seen over time.
        if (_requests.Count > 4096)
        {
            PruneExpiredKeys(windowStart);
        }

        var timestamps = _requests.GetOrAdd(installId, _ => new List<DateTime>());

        lock (timestamps)
        {
            // Evict expired timestamps outside the rolling window
            timestamps.RemoveAll(t => t < windowStart);

            if (timestamps.Count >= _limitPerMinute)
            {
                var oldestInWindow = timestamps.First();
                var retryAfter = Math.Max(1, (int)Math.Ceiling((oldestInWindow + _windowDuration - now).TotalSeconds));
                return (false, 0, retryAfter);
            }

            timestamps.Add(now);
            var remaining = Math.Max(0, _limitPerMinute - timestamps.Count);
            return (true, remaining, 0);
        }
    }

    private void PruneExpiredKeys(DateTime windowStart)
    {
        foreach (var pair in _requests)
        {
            var remove = false;
            lock (pair.Value)
            {
                pair.Value.RemoveAll(t => t < windowStart);
                remove = pair.Value.Count == 0;
            }
            if (remove) _requests.TryRemove(pair);
        }
    }

    /// <summary>
    /// Resets all tracked rate limits (primarily for unit test isolation).
    /// </summary>
    public void Reset()
    {
        _requests.Clear();
    }

    public int Limit => _limitPerMinute;
    public TimeSpan WindowDuration => _windowDuration;
}

/// <summary>
/// Per-network sliding-window limit. It limits requests by client address so
/// rotating the X-Install-Id header cannot bypass the per-install quota.
/// </summary>
public sealed class GlobalRateLimiter
{
    private readonly RateLimiter _limiter;

    public GlobalRateLimiter(IConfiguration configuration)
    {
        var limit = int.TryParse(configuration["GLOBAL_RATE_LIMIT"], out var value) && value > 0
            ? value
            : 120;
        _limiter = new RateLimiter(limitPerMinute: limit);
    }

    public (bool isAllowed, int remaining, int retryAfterSeconds) CheckLimit(string clientKey) =>
        _limiter.CheckLimit(clientKey);

    public int Limit => _limiter.Limit;
}
