using System.Net;
using System.Net.Http.Json;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class GeminiTests
{
    private static readonly GenerateLessonRequest Notes = new("private-hash",
        ["Plants use sunlight for photosynthesis.", "Chlorophyll absorbs light in plant cells."],
        "ADHD", null, "test");

    private sealed class LiveFactAttribute : FactAttribute
    {
        public LiveFactAttribute()
        {
            if (Environment.GetEnvironmentVariable("TEST_LIVE_GEMINI") != "1")
                Skip = "Set TEST_LIVE_GEMINI=1 to send synthetic notes to Gemini.";
        }
    }

    [LiveFact]
    public async Task LiveSyntheticLesson()
    {
        using var factory = new Microsoft.AspNetCore.Mvc.Testing.WebApplicationFactory<Program>();
        using var client = factory.CreateClient();
        client.DefaultRequestHeaders.Add("X-Api-Key", Environment.GetEnvironmentVariable("NEUROSCRIPT_PROXY_API_KEY"));
        using var response = await client.PostAsJsonAsync("/api/v1/lessons/generate", Notes);
        response.EnsureSuccessStatusCode();
        var lesson = await response.Content.ReadFromJsonAsync<LessonDto>();
        Assert.Equal("cloud", lesson!.Meta.Source);
        Assert.NotEmpty(lesson.Flashcards);
        Assert.NotEmpty(lesson.ConceptMap.Nodes);
    }
    [Theory]
    [InlineData(1)]
    [InlineData(3)]
    public async Task ValidatesCitationsAndKeepsMetadataLocal(int line)
    {
        using var client = new HttpClient(new Stub(line));
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        if (line > Notes.Lines.Count)
            await Assert.ThrowsAsync<InvalidDataException>(() => generator.GenerateLessonAsync(Notes));
        else
        {
            var lesson = await generator.GenerateLessonAsync(Notes);
            Assert.Equal("cloud", lesson.Meta.Source);
            Assert.Equal(Notes.Profile, lesson.Meta.Profile);
            Assert.Equal(string.Join("\n", Notes.Lines), lesson.RawNotes);
        }
    }

    [Fact]
    public async Task DropsEdgesThatPointToMissingNodes()
    {
        using var client = new HttpClient(new BadEdgeStub());
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var lesson = await generator.GenerateLessonAsync(Notes);
        Assert.Equal(2, lesson.ConceptMap.Nodes.Count);
        Assert.Single(lesson.ConceptMap.Edges);
        Assert.Equal("n1", lesson.ConceptMap.Edges[0].From);
        Assert.Equal("n2", lesson.ConceptMap.Edges[0].To);
        Assert.Equal(2, lesson.Flashcards.Count);
    }

    [Fact]
    public async Task BusyUpstreamMapsToRetryableUpstreamError()
    {
        using var client = new HttpClient(new ErrorStub(HttpStatusCode.ServiceUnavailable, null));
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => generator.GenerateLessonAsync(Notes));
        Assert.Equal("RATE_LIMITED", ex.ErrorCode);
        Assert.Equal(503, ex.StatusCode);
    }

    private sealed class BadEdgeStub : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            var text = System.Text.Json.JsonSerializer.Serialize(new
            {
                title = "Plants",
                conceptMap = new ConceptMapDto(
                    [new("n1", "Plants", [1]), new("n2", "Chlorophyll", [2])],
                    [new("n1", "n2", "uses"), new("n1", "sunlight", "needs"), new("n2", "", "uses")]),
                flashcards = new[]
                {
                    new FlashcardDto("c1", "What do plants use?", "Sunlight", [1]),
                    new FlashcardDto("c2", "What absorbs light?", "Chlorophyll", [2])
                }
            });
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = JsonContent.Create(new { candidates = new[] { new {
                    finishReason = "STOP", content = new { parts = new[] { new { text } } }
                } } })
            });
        }
    }

    [Theory]
    [InlineData(HttpRequestError.NameResolutionError, 2)]
    [InlineData(HttpRequestError.SecureConnectionError, 2)]
    [InlineData(HttpRequestError.ResponseEnded, 1)]
    public async Task OnlyRetryFailuresBeforeDelivery(HttpRequestError error, int attempts)
    {
        var handler = new TransportFailure(error);
        using var client = new HttpClient(handler);
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        await Assert.ThrowsAsync<HttpRequestException>(() => generator.GenerateLessonAsync(Notes));
        Assert.Equal(attempts, handler.Calls);
    }

    [Theory]
    [InlineData(true, 3)]
    [InlineData(false, 1)]
    public async Task RetryOnlyIsolatedConnectionTimeout(bool isolated, int attempts)
    {
        var handler = new ConnectFailure();
        using var client = new HttpClient(handler);
        if (isolated) client.Timeout = Timeout.InfiniteTimeSpan;
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => generator.GenerateLessonAsync(Notes));
        Assert.Equal(attempts, handler.Calls);
    }

    [Fact]
    public async Task GeminiRateLimitMapsToRetryableUpstreamError()
    {
        using var client = new HttpClient(new ErrorStub(HttpStatusCode.TooManyRequests, "17"));
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => generator.GenerateLessonAsync(Notes));
        Assert.Equal("RATE_LIMITED", ex.ErrorCode);
        Assert.Equal(429, ex.StatusCode);
        Assert.Equal(17, ex.RetryAfterSeconds);
    }

    [Fact]
    public async Task SafetyBlockedResponseMapsToContentBlocked()
    {
        using var client = new HttpClient(new SafetyStub());
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var ex = await Assert.ThrowsAsync<UpstreamException>(() => generator.GenerateLessonAsync(Notes));
        Assert.Equal("CONTENT_BLOCKED", ex.ErrorCode);
        Assert.Equal(400, ex.StatusCode);
    }

    private sealed class ErrorStub(HttpStatusCode status, string? retryAfter) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            var response = new HttpResponseMessage(status);
            if (retryAfter != null) response.Headers.TryAddWithoutValidation("Retry-After", retryAfter);
            return Task.FromResult(response);
        }
    }

    private sealed class SafetyStub : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            var response = new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = JsonContent.Create(new { candidates = new[] { new {
                    finishReason = "SAFETY", content = new { parts = new[] { new { text = "" } } }
                } } })
            };
            return Task.FromResult(response);
        }
    }

    private sealed class ConnectFailure : HttpMessageHandler
    {
        public int Calls { get; private set; }
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Calls++;
            throw new TaskCanceledException("Connect timeout", new TimeoutException());
        }
    }

    private sealed class TransportFailure(HttpRequestError error) : HttpMessageHandler
    {
        public int Calls { get; private set; }
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Calls++;
            throw new HttpRequestException(error);
        }
    }

    [Theory]
    [InlineData("ask","answer",1,true)]
    [InlineData("ask","answer",3,false)]
    [InlineData("ask","correct",1,false)]
    [InlineData("grade","retry",1,true)]
    [InlineData("grade","correct",1,true)]
    [InlineData("hint","answer",2,true)]
    public async Task TutorChecksEvidenceAndAction(string action, string result, int line, bool valid)
    {
        using var client = new HttpClient(new TutorStub(result,line));
        var tutor = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var turn = new TutorTurn(action,"Water",["Student: Plants"],"What helps plants?", "Literal", "Auto");
        Assert.True(turn.Valid());
        Assert.False((turn with {Message = new string('x',1001)}).Valid());
        var task = tutor.TeachAsync(Notes with {Mode="tutor",Tutor=turn},default);
        if (valid)
        {
            var response = await task;
            Assert.Equal(result,response.Result);
            if (action=="hint" || result=="retry") Assert.Contains($"line {line}",response.Text);
        }
        else await Assert.ThrowsAsync<InvalidDataException>(()=>task);
    }

    private sealed class TutorStub(string result,int line):HttpMessageHandler
    {
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)
        {
            var body = await request.Content!.ReadAsStringAsync(token);
            Assert.DoesNotContain(Notes.Profile,body);
            Assert.DoesNotContain(Notes.NoteHash,body);
            Assert.Contains("Student: Plants",body);
            var text = System.Text.Json.JsonSerializer.Serialize(new TutorReply("Look at the notes.",result,[line]));
            return new HttpResponseMessage(HttpStatusCode.OK){
                Content=JsonContent.Create(new {candidates=new[]{new {finishReason="STOP",content=new {parts=new[]{new {text}}}}}})
            };
        }
    }

    private sealed class Stub(int line) : HttpMessageHandler
    {
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Assert.Equal("test-only", request.Headers.GetValues("x-goog-api-key").Single());
            Assert.DoesNotContain("test-only", request.RequestUri!.ToString());
            var body = await request.Content!.ReadAsStringAsync(token);
            Assert.DoesNotContain(Notes.NoteHash, body);
            Assert.DoesNotContain(Notes.Profile, body);
            var text = System.Text.Json.JsonSerializer.Serialize(new
            {
                title = "Plants",
                conceptMap = new ConceptMapDto([new("n", "Plants", [1])], []),
                flashcards = new[] { new FlashcardDto("c", "What do plants use?", "Sunlight", [line]) }
            });
            return new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = JsonContent.Create(new { candidates = new[] { new {
                    finishReason = "STOP", content = new { parts = new[] { new { text } } }
                } } })
            };
        }
    }
}
