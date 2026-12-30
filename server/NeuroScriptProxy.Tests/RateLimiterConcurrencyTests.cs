using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class RateLimiterConcurrencyTests
{
    [Fact]
    public async Task ConcurrentRequests_NeverExceedLimit()
    {
        var limiter = new RateLimiter(limitPerMinute: 10);
        var results = await Task.WhenAll(Enumerable.Range(0, 200)
            .Select(_ => Task.Run(() => limiter.CheckLimit("same-install").isAllowed)));
        Assert.Equal(10, results.Count(allowed => allowed));
        Assert.Equal(190, results.Count(allowed => !allowed));
    }

    [Fact]
    public async Task ConcurrentDistinctInstallIds_EachGetOwnQuota()
    {
        var limiter = new RateLimiter(limitPerMinute: 2);
        var tasks = Enumerable.Range(0, 50).Select(async i =>
        {
            var key = $"install-{i}";
            var a = limiter.CheckLimit(key).isAllowed;
            var b = limiter.CheckLimit(key).isAllowed;
            var c = limiter.CheckLimit(key).isAllowed;
            await Task.Yield();
            return a && b && !c;
        });
        Assert.All(await Task.WhenAll(tasks), ok => Assert.True(ok));
    }

    [Fact]
    public void RemainingQuota_NeverGoesBelowZero()
    {
        var limiter = new RateLimiter(limitPerMinute: 2);
        limiter.CheckLimit("k");
        limiter.CheckLimit("k");
        var (allowed, remaining, retryAfter) = limiter.CheckLimit("k");
        Assert.False(allowed);
        Assert.Equal(0, remaining);
        Assert.InRange(retryAfter, 1, 60);
    }
}
