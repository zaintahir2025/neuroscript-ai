// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Security/ProxyGuard.cs
//
// Shared authentication, client-key and rate-limit key helpers for the proxy.
// ============================================================================

using System.Security.Cryptography;
using System.Text;
using Microsoft.Extensions.Configuration;

namespace NeuroScriptProxy.Security;

public static class ProxyGuard
{
    /// <summary>Reads the configured client key from configuration or environment.</summary>
    public static string? ResolveConfiguredKey(IConfiguration configuration)
    {
        var key = configuration["NEUROSCRIPT_PROXY_API_KEY"];
        if (string.IsNullOrWhiteSpace(key))
            key = Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY");
        return string.IsNullOrWhiteSpace(key) ? null : key;
    }

    /// <summary>
    /// Compares the supplied and configured keys in constant time. Both values
    /// are hashed first so the comparison time does not depend on key length.
    /// </summary>
    public static bool Matches(string? supplied, string configured)
    {
        var suppliedHash = SHA256.HashData(Encoding.UTF8.GetBytes(supplied ?? string.Empty));
        var expectedHash = SHA256.HashData(Encoding.UTF8.GetBytes(configured));
        return CryptographicOperations.FixedTimeEquals(suppliedHash, expectedHash);
    }

    /// <summary>Bounds oversized install IDs before they become limiter keys.</summary>
    public static string NormalizeInstallId(string? installId)
    {
        var value = string.IsNullOrWhiteSpace(installId)
            ? "anonymous-client"
            : installId.Trim();
        if (value.Length > 128)
            value = "id-" + Convert.ToHexString(
                SHA256.HashData(Encoding.UTF8.GetBytes(value)));
        return value;
    }

    /// <summary>Masks an install ID for audit logs.</summary>
    public static string MaskInstallId(string installId) =>
        installId.Length > 8
            ? $"{installId[..4]}...{installId[^4..]}"
            : "****";
}
