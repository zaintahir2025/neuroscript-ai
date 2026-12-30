// Integration tests for the hardened chat, lesson, health, error and security
// behavior of the ASP.NET Core proxy host.
using System.Net;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class BackendHardeningTests : IClassFixture<WebApplicationFactory<Program>>
{
    private const string ValidApiKey = "test-secret-key-hardening";
    private readonly WebApplicationFactory<Program> _factory;

    public BackendHardeningTests(WebApplicationFactory<Program> factory)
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

    private HttpClient Client(string? installId = null, string? apiKey = ValidApiKey)
    {
        var client = _factory.CreateClient();
        if (apiKey != null) client.DefaultRequestHeaders.Add("X-Api-Key", apiKey);
        if (installId != null) client.DefaultRequestHeaders.Add("X-Install-Id", installId);
        return client;
    }

    private static ChatRequest ChatPayload() => new(
        [new ChatMessageDto("user", "Cell: basic unit of life.")],
        "Dyslexia", "English", "0.5.0");

    private static GenerateLessonRequest LessonPayload() => new(
        "hash_hardening", ["Cell: basic unit of life."], "Dyslexia", "standard", "0.5.0");

    private static async Task<ProblemDetailsDto> ReadProblem(HttpResponseMessage response)
    {
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
        var problem = await response.Content.ReadFromJsonAsync<ProblemDetailsDto>();
        Assert.NotNull(problem);
        return problem!;
    }

    [Fact]
    public async Task Chat_MissingOrWrongKey_Returns401WithoutLeakingConfig()
    {
        using var noKey = Client(apiKey: null);
        var missing = await noKey.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.Unauthorized, missing.StatusCode);
        Assert.Equal("UNAUTHORIZED", (await ReadProblem(missing)).ErrorCode);
        Assert.True(missing.Headers.Contains("X-Correlation-ID"));

        using var wrong = Client(apiKey: "wrong-key");
        var bad = await wrong.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.Unauthorized, bad.StatusCode);

        using var padded = Client(apiKey: ValidApiKey + " ");
        var paddedResponse = await padded.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.Unauthorized, paddedResponse.StatusCode);
    }

    [Fact]
    public async Task Chat_ValidRequest_ReturnsMockReplyWithRateLimitHeaders()
    {
        using var client = Client("chat-ok-1");
        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        Assert.True(response.Headers.Contains("X-RateLimit-Limit"));
        Assert.True(response.Headers.Contains("X-RateLimit-Remaining"));
        Assert.True(response.Headers.Contains("X-Correlation-ID"));
        var reply = await response.Content.ReadFromJsonAsync<ChatReply>();
        Assert.NotNull(reply);
        Assert.Equal("Mock", reply!.Provider);
        Assert.Contains("Big picture", reply.Reply);
        Assert.DoesNotContain("Cell: basic unit of life", reply.Provider);
    }

    [Theory]
    [InlineData("[]")]
    [InlineData("not-json")]
    public async Task Chat_InvalidPayload_Returns400Problem(string body)
    {
        using var client = Client("chat-invalid-" + body.GetHashCode());
        using var content = new StringContent(
            body == "[]"
                ? "{\"messages\":[],\"profile\":\"Dyslexia\"}"
                : "{not-json",
            Encoding.UTF8, "application/json");
        var response = await client.PostAsync("/api/v1/chat", content);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var problem = await ReadProblem(response);
        Assert.Equal("INVALID_INPUT", problem.ErrorCode);
        Assert.DoesNotContain("Json", problem.Detail, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public async Task Chat_RateLimitExceeded_Returns429AndRetryAfter()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<RateLimiter>();
                services.AddSingleton(new RateLimiter(limitPerMinute: 1));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "chat-limit-1");

        var first = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.OK, first.StatusCode);
        var second = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal((HttpStatusCode)429, second.StatusCode);
        Assert.True(second.Headers.Contains("Retry-After"));
        var problem = await ReadProblem(second);
        Assert.Equal("RATE_LIMITED", problem.ErrorCode);
    }

    [Fact]
    public async Task Chat_NetworkLimit_BlocksRotatingInstallIds()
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
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);

        for (var i = 0; i < 2; i++)
        {
            client.DefaultRequestHeaders.Remove("X-Install-Id");
            client.DefaultRequestHeaders.Add("X-Install-Id", $"chat-net-{i}");
            var ok = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
            Assert.Equal(HttpStatusCode.OK, ok.StatusCode);
        }
        client.DefaultRequestHeaders.Remove("X-Install-Id");
        client.DefaultRequestHeaders.Add("X-Install-Id", "chat-net-2");
        var blocked = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal((HttpStatusCode)429, blocked.StatusCode);
        Assert.True(blocked.Headers.Contains("Retry-After"));
    }

    [Fact]
    public async Task Chat_UpstreamRateLimit_ReturnsSafeProblemWithRetryAfter()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IChatGenerator>();
                services.AddSingleton<IChatGenerator>(new ThrowingChat(
                    new UpstreamException("RATE_LIMITED", "Busy.", 429, 13)));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "chat-upstream-429");

        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal((HttpStatusCode)429, response.StatusCode);
        Assert.Equal("13", response.Headers.GetValues("Retry-After").Single());
        var problem = await ReadProblem(response);
        Assert.Equal("RATE_LIMITED", problem.ErrorCode);
        Assert.DoesNotContain("UpstreamException", problem.Detail);
    }

    [Fact]
    public async Task Chat_UpstreamTimeout_Returns504WithSafeCode()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IChatGenerator>();
                services.AddSingleton<IChatGenerator>(new ThrowingChat(
                    new OperationCanceledException("deadline")));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "chat-timeout");

        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.GatewayTimeout, response.StatusCode);
        var problem = await ReadProblem(response);
        Assert.Equal("UPSTREAM_TIMEOUT", problem.ErrorCode);
        Assert.DoesNotContain("deadline", problem.Detail);
    }

    [Fact]
    public async Task Chat_UnexpectedError_Returns502WithoutInternalDetail()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<IChatGenerator>();
                services.AddSingleton<IChatGenerator>(new ThrowingChat(
                    new InvalidOperationException("secret-internal-detail")));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "chat-generic");

        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal(HttpStatusCode.BadGateway, response.StatusCode);
        var problem = await ReadProblem(response);
        Assert.Equal("UPSTREAM_ERROR", problem.ErrorCode);
        Assert.DoesNotContain("secret-internal-detail", problem.Detail);
    }

    [Fact]
    public async Task Lesson_MalformedJson_Returns400Problem()
    {
        using var client = Client("lesson-bad-json");
        using var content = new StringContent("{broken", Encoding.UTF8, "application/json");
        var response = await client.PostAsync("/api/v1/lessons/generate", content);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("INVALID_INPUT", (await ReadProblem(response)).ErrorCode);
    }

    [Fact]
    public async Task Lesson_DeclaredOversizedBody_Returns413Problem()
    {
        using var client = Client("lesson-big-body");
        var huge = "{\"noteHash\":\"x\",\"lines\":[\"" + new string('a', 300 * 1024) + "\"],\"profile\":\"Dyslexia\",\"clientVersion\":\"0.5.0\"}";
        using var content = new StringContent(huge, Encoding.UTF8, "application/json");
        var response = await client.PostAsync("/api/v1/lessons/generate", content);
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, response.StatusCode);
        Assert.Equal("PAYLOAD_TOO_LARGE", (await ReadProblem(response)).ErrorCode);
    }

    [Fact]
    public async Task Lesson_UpstreamTimeout_Returns504WithSafeCode()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<ILessonGenerator>();
                services.AddSingleton<ILessonGenerator>(new ThrowingLesson(
                    new OperationCanceledException("ci-deadline")));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "lesson-timeout");

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", LessonPayload());
        Assert.Equal(HttpStatusCode.GatewayTimeout, response.StatusCode);
        var problem = await ReadProblem(response);
        Assert.Equal("UPSTREAM_TIMEOUT", problem.ErrorCode);
        Assert.DoesNotContain("ci-deadline", problem.Detail);
    }

    [Fact]
    public async Task Lesson_UnexpectedError_Returns502WithoutInternalDetail()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureServices(services =>
            {
                services.RemoveAll<ILessonGenerator>();
                services.AddSingleton<ILessonGenerator>(new ThrowingLesson(
                    new InvalidOperationException("lesson-secret")));
            });
        });
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", ValidApiKey);
        client.DefaultRequestHeaders.Add("X-Install-Id", "lesson-generic");

        var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", LessonPayload());
        Assert.Equal(HttpStatusCode.BadGateway, response.StatusCode);
        var problem = await ReadProblem(response);
        Assert.Equal("UPSTREAM_ERROR", problem.ErrorCode);
        Assert.DoesNotContain("lesson-secret", problem.Detail);
    }

    [Fact]
    public async Task Proxy_WithNoConfiguredKey_Returns503Problem()
    {
        var factory = _factory.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) =>
            {
                config.AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["NEUROSCRIPT_PROXY_API_KEY"] = ""
                });
            });
        });
        using var client = factory.CreateClient();
        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        if (Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY") is null)
        {
            Assert.Equal(HttpStatusCode.ServiceUnavailable, response.StatusCode);
            Assert.Equal("PROXY_NOT_CONFIGURED", (await ReadProblem(response)).ErrorCode);
        }
        else
        {
            Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
        }
    }

    [Fact]
    public async Task Health_AllProbesReturnProviderAndTimestamp()
    {
        using var client = _factory.CreateClient();
        foreach (var path in new[] { "/health", "/health/live", "/health/ready" })
        {
            var response = await client.GetAsync(path);
            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            var body = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.Equal("Healthy", body.GetProperty("status").GetString());
            Assert.False(string.IsNullOrWhiteSpace(body.GetProperty("provider").GetString()));
            Assert.True(body.TryGetProperty("timestamp", out _));
        }
    }

    [Fact]
    public async Task CorrelationId_ValidValueIsEchoedAndInvalidValueIsReplaced()
    {
        using var client = Client("corr-1");
        using var first = new HttpRequestMessage(HttpMethod.Get, "/health");
        first.Headers.Add("X-Correlation-ID", "abc-123");
        var ok = await client.SendAsync(first);
        Assert.Equal("abc-123", ok.Headers.GetValues("X-Correlation-ID").Single());

        using var second = new HttpRequestMessage(HttpMethod.Get, "/health");
        second.Headers.Add("X-Correlation-ID", new string('x', 100));
        var replaced = await client.SendAsync(second);
        var value = replaced.Headers.GetValues("X-Correlation-ID").Single();
        Assert.NotEqual(new string('x', 100), value);
        Assert.False(string.IsNullOrWhiteSpace(value));
    }

    [Fact]
    public async Task ProblemResponses_CarrySecurityHeaders()
    {
        using var client = Client(apiKey: "bad");
        var response = await client.PostAsJsonAsync("/api/v1/chat", ChatPayload());
        Assert.Equal("nosniff", response.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.Equal("DENY", response.Headers.GetValues("X-Frame-Options").Single());
        Assert.Contains("no-store", response.Headers.CacheControl!.ToString());
    }

    private sealed class ThrowingChat(Exception error) : IChatGenerator
    {
        public string ProviderName => "Test";
        public Task<ChatReply> ReplyAsync(ChatRequest request, CancellationToken cancellationToken = default) =>
            throw error;
    }

    private sealed class ThrowingLesson(Exception error) : ILessonGenerator
    {
        public string ProviderName => "Test";
        public Task<LessonDto> GenerateLessonAsync(GenerateLessonRequest request, CancellationToken cancellationToken = default) =>
            throw error;
    }
}
