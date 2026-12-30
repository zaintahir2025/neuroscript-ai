// Tests the M3 proxy's health response, authentication, payload validation,
// and mock lesson endpoint through the ASP.NET Core in-memory test host.
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class ProxyEndpointTests : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly WebApplicationFactory<Program> _factory;
    private const string ValidApiKey = "test-secret-key-12345";

    public ProxyEndpointTests(WebApplicationFactory<Program> factory)
    {
        _factory = factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["NEUROSCRIPT_PROXY_API_KEY"] = ValidApiKey
                });
            });
        });
    }

    [Fact]
    public async Task ConcurrentSyntheticLessonsRespectLimits()
    {
        using var client = _factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        var watch = System.Diagnostics.Stopwatch.StartNew();
        var calls = Enumerable.Range(0, 50).Select(async i =>
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, "/api/v1/lessons/generate");
            req.Headers.Add("X-Install-Id", $"stress-install-{i:D4}");
            req.Content = JsonContent.Create(new GenerateLessonRequest("synthetic", ["Roots absorb water."], "ADHD", "standard", "test"));
            using var response = await client.SendAsync(req);
            return response.StatusCode;
        });
        var codes = await Task.WhenAll(calls);
        Assert.Contains(HttpStatusCode.OK, codes);
        Assert.All(codes, c => Assert.True(c == HttpStatusCode.OK || c == HttpStatusCode.TooManyRequests));
        Console.WriteLine($"Mock 50 concurrent requests in {watch.ElapsedMilliseconds} ms, OK {codes.Count(c=>c==HttpStatusCode.OK)}, rate limited {codes.Count(c=>c==HttpStatusCode.TooManyRequests)}");
    }

    [Fact]
    public async Task HealthEndpoint_Returns200OkWithStatus()
    {
        var client = _factory.CreateClient();
        var response = await client.GetAsync("/health");

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var body = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("Healthy", body.GetProperty("status").GetString());
    }

    [Fact]
    public async Task GenerateLesson_MissingApiKey_Returns401Unauthorized()
    {
        var client = _factory.CreateClient();
        var payload = new GenerateLessonRequest(
            NoteHash: "test_hash_01",
            Lines: new List<string> { "Line 1: Cells contain mitochondria." },
            Profile: "Dyslexia",
            Mode: "standard",
            ClientVersion: "0.3.0"
        );

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    public async Task GenerateLesson_ValidApiKey_Returns200OkWithLesson()
    {
        var client = _factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "inst_test_uuid_99");

        var payload = new GenerateLessonRequest(
            NoteHash: "test_hash_photosynthesis",
            Lines: new List<string>
            {
                "Photosynthesis occurs within chloroplasts in green plants.",
                "Chlorophyll pigments capture solar radiant energy."
            },
            Profile: "ADHD",
            Mode: "standard",
            ClientVersion: "0.3.0"
        );

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        Assert.True(response.Headers.Contains("X-RateLimit-Limit"));
        Assert.True(response.Headers.Contains("X-RateLimit-Remaining"));

        var lesson = await response.Content.ReadFromJsonAsync<LessonDto>();
        Assert.NotNull(lesson);
        Assert.Equal(1, lesson.SchemaVersion);
        Assert.NotEmpty(lesson.Flashcards);
        Assert.NotNull(lesson.ConceptMap);
    }

    [Fact]
    public async Task GenerateLesson_ExceedingLineLimit_Returns413PayloadTooLarge()
    {
        var client = _factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "inst_limit_lines");

        // Generate 205 lines (exceeds 200 line maximum)
        var lines = Enumerable.Range(1, 205).Select(i => $"Line {i}: Note text content.").ToList();
        var payload = new GenerateLessonRequest(
            NoteHash: "too_many_lines_hash",
            Lines: lines,
            Profile: "Autism",
            Mode: "standard",
            ClientVersion: "0.3.0"
        );

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);

        var problem = await response.Content.ReadFromJsonAsync<ProblemDetailsDto>();
        Assert.NotNull(problem);
        Assert.Equal("LINE_LIMIT_EXCEEDED", problem.ErrorCode);
    }

    [Fact]
    public async Task GenerateLesson_RateLimitExceeded_Returns429WithRetryAfter()
    {
        // Custom factory with tight 2 req limit
        var customFactory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.AddSingleton(new RateLimiter(limitPerMinute: 2));
            });
        });

        var client = customFactory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        var installId = "device-flood-test";
        client.DefaultRequestHeaders.Add("X-Install-Id", installId);

        var payload = new GenerateLessonRequest(
            NoteHash: "burst_hash",
            Lines: new List<string> { "Test note line." },
            Profile: "ADHD",
            Mode: "standard",
            ClientVersion: "0.3.0"
        );

        // 1st and 2nd should pass
        var r1 = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        var r2 = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal(HttpStatusCode.OK, r1.StatusCode);
        Assert.Equal(HttpStatusCode.OK, r2.StatusCode);

        // 3rd must trigger 429
        var r3 = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal((HttpStatusCode)429, r3.StatusCode);
        Assert.True(r3.Headers.Contains("Retry-After"));
    }

    [Fact]
    public async Task Responses_IncludeSecurityHeadersAndNoStore()
    {
        var client = _factory.CreateClient();
        var response = await client.GetAsync("/health");

        Assert.Equal("nosniff", response.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.Equal("DENY", response.Headers.GetValues("X-Frame-Options").Single());
        Assert.True(response.Headers.Contains("Referrer-Policy"));
        Assert.True(response.Headers.Contains("Permissions-Policy"));
        Assert.Contains("no-store", response.Headers.CacheControl!.ToString());
    }

    [Fact]
    public async Task GenerateLesson_UpstreamRateLimit_Returns429WithRetryAfter()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<ILessonGenerator>();
                services.AddSingleton<ILessonGenerator>(new ThrowingGenerator(
                    new UpstreamException("RATE_LIMITED", "Busy.", 429, 17)));
            });
        });
        var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "inst_upstream_429");

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", ValidPayload());

        Assert.Equal((HttpStatusCode)429, response.StatusCode);
        Assert.Equal("17", response.Headers.GetValues("Retry-After").Single());
        var problem = await response.Content.ReadFromJsonAsync<ProblemDetailsDto>();
        Assert.Equal("RATE_LIMITED", problem!.ErrorCode);
        Assert.DoesNotContain("UpstreamException", problem.Detail);
    }

    [Fact]
    public async Task GenerateLesson_ContentBlocked_Returns400WithSafeCode()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<ILessonGenerator>();
                services.AddSingleton<ILessonGenerator>(new ThrowingGenerator(
                    new UpstreamException("CONTENT_BLOCKED", "Try editing the text or use offline cards.", 400)));
            });
        });
        var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "inst_blocked");

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", ValidPayload());

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var problem = await response.Content.ReadFromJsonAsync<ProblemDetailsDto>();
        Assert.Equal("CONTENT_BLOCKED", problem!.ErrorCode);
    }

    [Fact]
    public async Task GenerateLesson_NetworkLimit_BlocksRotatingInstallIds()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["GLOBAL_RATE_LIMIT"] = "2"
                });
            });
        });
        var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        var payload = ValidPayload();

        for (var i = 0; i < 2; i++)
        {
            client.DefaultRequestHeaders.Remove("X-Install-Id");
            client.DefaultRequestHeaders.Add("X-Install-Id", $"inst_rotate_{i}");
            var ok = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
            Assert.Equal(HttpStatusCode.OK, ok.StatusCode);
        }

        client.DefaultRequestHeaders.Remove("X-Install-Id");
        client.DefaultRequestHeaders.Add("X-Install-Id", "inst_rotate_2");
        var blocked = await client.PostAsJsonAsync("/api/v1/lessons/generate", payload);
        Assert.Equal((HttpStatusCode)429, blocked.StatusCode);
        Assert.True(blocked.Headers.Contains("Retry-After"));
    }

    [Fact]
    public async Task GenerateLesson_OversizedInstallId_IsAcceptedButBounded()
    {
        var client = _factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", new string('a', 5000));

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", ValidPayload());

        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    private static GenerateLessonRequest ValidPayload() => new(
        NoteHash: "test_hash_security",
        Lines: new List<string> { "Line 1: Cells contain mitochondria." },
        Profile: "Dyslexia",
        Mode: "standard",
        ClientVersion: "0.4.2");

    private sealed class ThrowingGenerator(UpstreamException error) : ILessonGenerator
    {
        public string ProviderName => "Test";
        public Task<LessonDto> GenerateLessonAsync(
            GenerateLessonRequest request,
            CancellationToken cancellationToken = default) => throw error;
    }
}
