// Unit tests for the provider-independent chat layer and its Gemini transport.
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class ChatServiceTests
{
    private static ChatRequest Request() => new(
        [
            new ChatMessageDto("user", "Cell: basic unit of life."),
            new ChatMessageDto("assistant", "A cell is the basic unit."),
            new ChatMessageDto("user", "What is a cell?")
        ],
        "ADHD", "English", "0.5.0");

    [Fact]
    public async Task MockReply_IsDeterministicAndUsesOnlyInput()
    {
        var service = new MockChatService();
        var first = await service.ReplyAsync(Request());
        var second = await service.ReplyAsync(Request());
        Assert.Equal("Mock", first.Provider);
        Assert.Equal(first.Reply, second.Reply);
        Assert.Contains("## Big picture", first.Reply);
        Assert.Contains("Cell", first.Reply);
        Assert.Equal("Mock chat (rule-based)", service.ProviderName);
    }

    [Fact]
    public async Task MockReply_WithNoNotes_ReturnsGuidance()
    {
        var service = new MockChatService();
        var reply = await service.ReplyAsync(new ChatRequest(
            [new ChatMessageDto("user", "   ")], "Dyslexia", "English", "0.5.0"));
        Assert.Contains("No notes were found", reply.Reply);
        Assert.Equal("Mock", reply.Provider);
    }

    [Fact]
    public async Task MockReply_HonorsCancellation()
    {
        var service = new MockChatService();
        using var cts = new CancellationTokenSource();
        cts.Cancel();
        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => service.ReplyAsync(Request(), cts.Token));
    }

    [Fact]
    public async Task MockReply_ManyConcurrentCallsAreStable()
    {
        var service = new MockChatService();
        var replies = await Task.WhenAll(Enumerable.Range(0, 100)
            .Select(_ => Task.Run(() => service.ReplyAsync(Request()))));
        Assert.All(replies, reply =>
        {
            Assert.Equal("Mock", reply.Provider);
            Assert.Contains("## Big picture", reply.Reply);
        });
    }

    [Fact]
    public async Task GeminiChat_ValidResponse_ReturnsTextAndSendsKeyInHeaderOnly()
    {
        var handler = new StubHandler(req =>
        {
            Assert.Equal("test-only", req.Headers.GetValues("x-goog-api-key").Single());
            Assert.DoesNotContain("test-only", req.RequestUri!.ToString());
            return JsonResponse(new
            {
                candidates = new[]
                {
                    new
                    {
                        finishReason = "STOP",
                        content = new
                        {
                            parts = new object[]
                            {
                                new { text = "Hello " },
                                new { thought = true, text = "hidden" },
                                new { text = "student." }
                            }
                        }
                    }
                }
            });
        });
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var reply = await service.ReplyAsync(Request());
        Assert.Equal("Hello student.", reply.Reply);
        Assert.Equal("Gemini", reply.Provider);
        Assert.Equal(1, handler.Calls);
        Assert.Contains("Always reply in English", handler.LastBody!);
        Assert.Contains("very short chunks", handler.LastBody!);
        Assert.DoesNotContain("ADHD", handler.LastBody!);
        Assert.Contains("What is a cell?", handler.LastBody!);
    }

    [Theory]
    [InlineData(HttpStatusCode.TooManyRequests, "17", "RATE_LIMITED", 429, 17)]
    [InlineData(HttpStatusCode.ServiceUnavailable, null, "RATE_LIMITED", 503, 20)]
    [InlineData(HttpStatusCode.InternalServerError, null, "UPSTREAM_ERROR", 502, null)]
    [InlineData(HttpStatusCode.BadRequest, null, "INVALID_REQUEST", 502, null)]
    [InlineData(HttpStatusCode.Unauthorized, null, "UPSTREAM_AUTH", 502, null)]
    [InlineData(HttpStatusCode.Forbidden, null, "UPSTREAM_AUTH", 502, null)]
    [InlineData(HttpStatusCode.NotFound, null, "MODEL_NOT_FOUND", 502, null)]
    public async Task GeminiChat_MapsUpstreamErrors(
        HttpStatusCode status, string? retryAfter, string code, int expectedStatus, int? expectedRetry)
    {
        var handler = new StubHandler(_ =>
        {
            var response = new HttpResponseMessage(status);
            if (retryAfter != null) response.Headers.TryAddWithoutValidation("Retry-After", retryAfter);
            return response;
        });
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => service.ReplyAsync(Request()));
        Assert.Equal(code, ex.ErrorCode);
        Assert.Equal(expectedStatus, ex.StatusCode);
        Assert.Equal(expectedRetry, ex.RetryAfterSeconds);
    }

    [Theory]
    [InlineData("not json")]
    [InlineData("{}")]
    [InlineData("{\"candidates\":[]}")]
    [InlineData("{\"candidates\":[{\"finishReason\":\"STOP\",\"content\":{\"parts\":[]}}]}")]
    public async Task GeminiChat_MalformedOrEmptyResponse_IsSafeUpstreamError(string raw)
    {
        var handler = new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent(raw, System.Text.Encoding.UTF8, "application/json")
        });
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => service.ReplyAsync(Request()));
        Assert.Equal("UPSTREAM_ERROR", ex.ErrorCode);
        Assert.Equal(502, ex.StatusCode);
    }

    [Theory]
    [InlineData("SAFETY")]
    [InlineData("PROHIBITED_CONTENT")]
    public async Task GeminiChat_SafetyFinishReason_ReturnsContentBlocked(string reason)
    {
        var handler = new StubHandler(_ => JsonResponse(new
        {
            candidates = new[] { new { finishReason = reason, content = new { parts = new[] { new { text = "" } } } } }
        }));
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => service.ReplyAsync(Request()));
        Assert.Equal("CONTENT_BLOCKED", ex.ErrorCode);
        Assert.Equal(400, ex.StatusCode);
    }

    [Fact]
    public async Task GeminiChat_PromptFeedbackBlockReason_ReturnsContentBlocked()
    {
        var handler = new StubHandler(_ => JsonResponse(new
        {
            promptFeedback = new { blockReason = "SAFETY" }
        }));
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => service.ReplyAsync(Request()));
        Assert.Equal("CONTENT_BLOCKED", ex.ErrorCode);
        Assert.Equal(400, ex.StatusCode);
    }

    [Theory]
    [InlineData(HttpRequestError.NameResolutionError, 2)]
    [InlineData(HttpRequestError.SecureConnectionError, 2)]
    [InlineData(HttpRequestError.ResponseEnded, 1)]
    public async Task GeminiChat_RetriesOnlyBeforeDelivery(HttpRequestError error, int attempts)
    {
        var handler = new StubHandler(_ => throw new HttpRequestException(error));
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        await Assert.ThrowsAsync<HttpRequestException>(() => service.ReplyAsync(Request()));
        Assert.Equal(attempts, handler.Calls);
    }

    [Fact]
    public async Task GeminiChat_RetryAfterHttpDate_IsParsed()
    {
        var handler = new StubHandler(_ =>
        {
            var response = new HttpResponseMessage(HttpStatusCode.TooManyRequests);
            response.Headers.RetryAfter = new System.Net.Http.Headers.RetryConditionHeaderValue(
                DateTimeOffset.UtcNow.AddSeconds(25));
            return response;
        });
        using var client = new HttpClient(handler);
        var service = new GeminiChatService(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => service.ReplyAsync(Request()));
        Assert.Equal("RATE_LIMITED", ex.ErrorCode);
        Assert.InRange(ex.RetryAfterSeconds!.Value, 20, 26);
    }

    [Theory]
    [InlineData("Roman Urdu", "Roman Urdu")]
    [InlineData("Urdu", "Urdu")]
    [InlineData(null, "English")]
    [InlineData("English", "English")]
    public void SystemPrompt_IncludesLanguageRule(string? language, string expected)
    {
        var prompt = GeminiChatService.SystemPrompt("Autism", language);
        Assert.Contains("literal language", prompt);
        Assert.Contains(expected, prompt);
    }

    private static HttpResponseMessage JsonResponse(object value) =>
        new(HttpStatusCode.OK) { Content = JsonContent.Create(value) };

    private sealed class StubHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public int Calls { get; private set; }
        public string? LastBody { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Calls++;
            LastBody = request.Content == null ? null : await request.Content.ReadAsStringAsync(token);
            return respond(request);
        }
    }
}
