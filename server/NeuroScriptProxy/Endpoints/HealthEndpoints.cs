// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: server/NeuroScriptProxy/Endpoints/HealthEndpoints.cs
//
// Liveness and readiness probes. /health stays compatible with existing
// clients and smoke scripts.
// ============================================================================

using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;

namespace NeuroScriptProxy.Endpoints;

public static class HealthEndpoints
{
    public static void MapHealthEndpoints(this WebApplication app)
    {
        static HealthResponse Healthy(ILessonGenerator generator) => new(
            Status: "Healthy",
            Timestamp: DateTime.UtcNow,
            Provider: generator.ProviderName);

        app.MapGet("/health", (ILessonGenerator generator) => Results.Ok(Healthy(generator)));
        app.MapGet("/health/live", (ILessonGenerator generator) => Results.Ok(Healthy(generator)));
        app.MapGet("/health/ready", (ILessonGenerator generator) => Results.Ok(Healthy(generator)));
    }
}
