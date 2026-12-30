using Microsoft.Extensions.Configuration;
using NeuroScriptProxy.Security;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class ProxyGuardTests
{
    [Fact]
    public void Matches_WorksForEqualKeysOnly()
    {
        Assert.True(ProxyGuard.Matches("secret-123", "secret-123"));
        Assert.False(ProxyGuard.Matches("secret-123", "secret-124"));
        Assert.False(ProxyGuard.Matches("secret-123 ", "secret-123"));
        Assert.False(ProxyGuard.Matches("", "secret-123"));
        Assert.False(ProxyGuard.Matches(null, "secret-123"));
    }

    [Fact]
    public void NormalizeInstallId_BoundsLongValuesDeterministically()
    {
        var raw = new string('a', 5000);
        var first = ProxyGuard.NormalizeInstallId(raw);
        var second = ProxyGuard.NormalizeInstallId(raw);
        Assert.Equal(first, second);
        Assert.StartsWith("id-", first);
        Assert.Equal(3 + 64, first.Length);
        Assert.NotEqual(raw, first);
    }

    [Theory]
    [InlineData(null, "anonymous-client")]
    [InlineData("   ", "anonymous-client")]
    [InlineData("  install-1  ", "install-1")]
    public void NormalizeInstallId_HandlesMissingAndPaddedValues(string? input, string expected)
    {
        Assert.Equal(expected, ProxyGuard.NormalizeInstallId(input));
    }

    [Theory]
    [InlineData("123456789", "1234...6789")]
    [InlineData("short", "****")]
    public void MaskInstallId_HidesMostOfTheValue(string input, string expected)
    {
        Assert.Equal(expected, ProxyGuard.MaskInstallId(input));
    }

    [Fact]
    public void ResolveConfiguredKey_ReturnsNullWhenMissing()
    {
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>())
            .Build();
        var previous = Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY");
        try
        {
            if (previous is null)
                Assert.Null(ProxyGuard.ResolveConfiguredKey(config));
            else
                Assert.NotNull(ProxyGuard.ResolveConfiguredKey(config));
        }
        finally
        {
            Environment.SetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY", previous);
        }
    }
}
