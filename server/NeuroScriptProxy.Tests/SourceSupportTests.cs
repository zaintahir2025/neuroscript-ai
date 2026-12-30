using System.Net;
using System.Net.Http.Json;
using NeuroScriptProxy.Models;
using NeuroScriptProxy.Services;
using Xunit;

namespace NeuroScriptProxy.Tests;

public class SourceSupportTests
{
    private static readonly string[] Lines =
    [
        "Plants use sunlight for photosynthesis.",
        "Chlorophyll absorbs light in plant cells."
    ];

    [Fact]
    public void SupportedText_SharesContentWordWithCitedLine()
    {
        Assert.True(SourceSupport.IsSupported("Plants make food", [1], Lines));
        Assert.True(SourceSupport.IsSupported("What absorbs light? Chlorophyll", [2], Lines));
    }

    [Fact]
    public void UnsupportedText_WithNoSharedContentWord_IsRejected()
    {
        Assert.False(SourceSupport.IsSupported("Volcanoes erupt lava", [1], Lines));
        Assert.False(SourceSupport.IsSupported("Plants", [0], Lines));
        Assert.False(SourceSupport.IsSupported("Plants", [3], Lines));
    }

    [Fact]
    public void StopWordsOnly_IsNotRejectedByLexicalCheck()
    {
        Assert.True(SourceSupport.IsSupported("What is the", [1], Lines));
    }

    [Theory]
    [InlineData("Plants use sunlight for photosynthesis.", 3)]
    [InlineData("Chlorophyll absorbs light in plant cells.", 5)]
    public void ContentWords_RemoveStopWordsAndShortWords(string text, int expected)
    {
        Assert.Equal(expected, SourceSupport.ContentWords(text).Count);
    }

    [Fact]
    public async Task Generator_RejectsUnsupportedGeneratedClaim()
    {
        using var client = new HttpClient(new Stub(
            title: "Plants",
            nodeLabel: "Volcanoes",
            cardQuestion: "What do volcanoes do?",
            cardAnswer: "Erupt lava"));
        var generator = new GeminiLessonGenerator(client, "test-only", "gemini-test");
        var request = new GenerateLessonRequest(
            "hash", Lines.ToList(), "ADHD", null, "test");
        await Assert.ThrowsAsync<InvalidDataException>(() =>
            generator.GenerateLessonAsync(request));
    }

    private sealed class Stub(string title, string nodeLabel, string cardQuestion, string cardAnswer) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            var text = System.Text.Json.JsonSerializer.Serialize(new
            {
                title,
                conceptMap = new ConceptMapDto(
                    [new("n1", nodeLabel, [1])], []),
                flashcards = new[]
                {
                    new FlashcardDto("c1", cardQuestion, cardAnswer, [1])
                }
            });
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK)
            {
                Content = JsonContent.Create(new
                {
                    candidates = new[]
                    {
                        new
                        {
                            finishReason = "STOP",
                            content = new { parts = new[] { new { text } } }
                        }
                    }
                })
            });
        }
    }
}
