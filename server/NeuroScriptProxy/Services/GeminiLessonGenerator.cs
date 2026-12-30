using System.Text.Json;
using NeuroScriptProxy.Models;

namespace NeuroScriptProxy.Services;

public sealed class GeminiLessonGenerator(HttpClient client, string key, string model) : ILessonGenerator
{
    public string ProviderName => "Gemini";

    private record Draft(string Title, ConceptMapDto ConceptMap, List<FlashcardDto> Flashcards);

    private static object Schema()
    {
        var str = new { type = "string" };
        var sourceLines = new { type = "array", items = new { type = "integer" } };
        object Required(object properties) => new
        {
            type = "object", properties,
            required = properties.GetType().GetProperties().Select(p => p.Name).ToArray()
        };
        object Rows(object properties) => new { type = "array", items = Required(properties) };
        return Required(new
        {
            title = str,
            conceptMap = Required(new
            {
                nodes = Rows(new { id = str, label = str, sourceLines }),
                edges = Rows(new { from = str, to = str, label = str })
            }),
            flashcards = Rows(new { id = str, question = str, answer = str, sourceLines })
        });
    }

    private static string Prompt(string version)
    {
        using var stream = typeof(GeminiLessonGenerator).Assembly
            .GetManifestResourceStream($"NeuroScriptProxy.Prompts.{version}.txt")
            ?? throw new InvalidOperationException("Missing instructions.");
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd().Trim();
    }

    public async Task<LessonDto> GenerateLessonAsync(GenerateLessonRequest request, CancellationToken cancellationToken = default)
    {
        var style = request.Profile switch
        {
            "ADHD" => "Use up to five short, focused cards.",
            "Autism" => "Use literal language and explicit relationships.",
            _ => "Use short sentences and simple vocabulary."
        };
        var instruction = Prompt("lesson-v1") + " " + style;
        var payload = new
        {
            systemInstruction = new { parts = new[] { new { text = instruction } } },
            contents = new[] { new { role = "user", parts = new[] { new {
                text = JsonSerializer.Serialize(request.Lines.Select((text, i) => new { line = i + 1, text }))
            } } } },
            generationConfig = new { temperature = 0.1, responseMimeType = "application/json", responseJsonSchema = Schema(), maxOutputTokens = 8192 }
        };
        var json = await CompleteAsync(payload, cancellationToken);
        var draft = JsonSerializer.Deserialize<Draft>(json, JsonSerializerOptions.Web);
        bool Invalid(List<int>? lines) => lines is not { Count: > 0 } ||
            lines.Any(n => n < 1 || n > request.Lines.Count || string.IsNullOrWhiteSpace(request.Lines[n - 1]));
        var nodes = new HashSet<string>();
        var cards = new HashSet<string>();
        if (string.IsNullOrWhiteSpace(draft?.Title) ||
            draft.ConceptMap?.Nodes is not { Count: > 0 and <= 10 } ||
            draft.ConceptMap.Nodes.Any(n => n == null || string.IsNullOrWhiteSpace(n.Id) ||
                !nodes.Add(n.Id) || string.IsNullOrWhiteSpace(n.Label) || Invalid(n.SourceLines) ||
                !SourceSupport.IsSupported(n.Label, n.SourceLines, request.Lines)) ||
            draft.ConceptMap.Edges == null ||
            draft.Flashcards is not { Count: > 0 and <= 10 } ||
            draft.Flashcards.Any(c => c == null || string.IsNullOrWhiteSpace(c.Id) || !cards.Add(c.Id) ||
                string.IsNullOrWhiteSpace(c.Question) || string.IsNullOrWhiteSpace(c.Answer) ||
                Invalid(c.SourceLines) ||
                !SourceSupport.IsSupported(c.Question + " " + c.Answer, c.SourceLines, request.Lines)))
            throw new InvalidDataException();
        // Models sometimes link to terms that are not nodes. Drop those links
        // and keep the cards and nodes; never invent a source line for a node.
        var edges = draft.ConceptMap.Edges
            .Where(e => e != null && nodes.Contains(e.From) && nodes.Contains(e.To) &&
                !string.IsNullOrWhiteSpace(e.Label))
            .DistinctBy(e => (e.From, e.To, e.Label))
            .ToList();
        return new LessonDto(1, draft.Title, new(request.Profile, "cloud", "gemini-v1"),
            new ConceptMapDto(draft.ConceptMap.Nodes, edges), draft.Flashcards, string.Join("\n", request.Lines));
    }

    private async Task<string> CompleteAsync(object payload, CancellationToken cancellationToken)
    {
        using var deadline = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        deadline.CancelAfter(TimeSpan.FromSeconds(45));
        using var response = await SendAsync(JsonSerializer.SerializeToUtf8Bytes(payload), deadline.Token);
        if (!response.IsSuccessStatusCode)
        {
            if ((int)response.StatusCode == 429)
            {
                var retryAfter = 60;
                if (response.Headers.RetryAfter?.Delta is { } delta)
                    retryAfter = Math.Max(1, (int)Math.Ceiling(delta.TotalSeconds));
                else if (response.Headers.RetryAfter?.Date is { } date)
                    retryAfter = Math.Max(1, (int)Math.Ceiling((date - DateTimeOffset.UtcNow).TotalSeconds));
                throw new UpstreamException(
                    "RATE_LIMITED",
                    "The lesson service is busy. Please try again in a short while.",
                    429,
                    retryAfter);
            }
            if ((int)response.StatusCode == 503)
                throw new UpstreamException(
                    "RATE_LIMITED",
                    "The lesson service is busy. Please try again in a short while.",
                    503,
                    20);
            response.EnsureSuccessStatusCode();
        }
        var result = await response.Content.ReadFromJsonAsync<JsonElement>(cancellationToken);
        var candidate = result.GetProperty("candidates")[0];
        var finishReason = candidate.TryGetProperty("finishReason", out var finish)
            ? finish.GetString()
            : null;
        if (finishReason != "STOP")
        {
            if (finishReason is "SAFETY" or "RECITATION" or "BLOCKLIST" or "PROHIBITED_CONTENT" or "SPII" or "IMAGE_SAFETY")
                throw new UpstreamException(
                    "CONTENT_BLOCKED",
                    "The AI could not create study material from this note. Try editing the text or use offline cards.",
                    400);
            throw new InvalidDataException();
        }
        return string.Concat(candidate.GetProperty("content").GetProperty("parts").EnumerateArray()
            .Where(p => !p.TryGetProperty("thought", out var thought) || !thought.GetBoolean())
            .Select(p => p.GetProperty("text").GetString()));
    }

    public async Task<TutorReply> TeachAsync(GenerateLessonRequest request, CancellationToken token)
    {
        var turn = request.Tutor!;
        var task = turn.Action switch
        {
            "grade" => "Assess Message against Question and notes by meaning. Accept paraphrases, spelling differences and mixed languages. If correct give specific feedback with result correct. Otherwise give one encouraging strategy to try, never state the correct answer or repeat the solution. Result retry.",
            "hint" => "Give a strategy for recalling Question. Never reveal the answer, including in a preamble. Result answer.",
            _ => "Resolve pronouns using History. Stay on the same subject unless asked to change. If the notes say nothing more about that subject, say so. Answer Message. Result answer."
        };
        var style = turn.Style switch
        {
            "Literal" => "Use literal wording, no metaphors. Clearly state cause and effect.",
            "Small steps" => "One idea at a time. Use up to three numbered short steps.",
            _ => "Use familiar words, short sentences and line breaks. Explain difficult terms."
        };
        var instruction = Prompt("tutor-v1") + $" {task} {style} Language: {turn.Language}.";
        var schema = new {
            type = "object", required = new[] {"text", "result", "sourceLines"},
            properties = new {
                text = new {type = "string"},
                result = new {type = "string", @enum = new[] {"answer","correct","retry","unsupported"}},
                sourceLines = new {type = "array", items = new {type = "integer"}}
            }
        };
        var data = new { notes = request.Lines.Select((text,i) => new {line=i+1,text}),
            turn.Message, turn.Question, turn.History };
        var json = await CompleteAsync(new {
            systemInstruction = new { parts = new[] { new { text = instruction } } },
            contents = new[] { new { role = "user", parts = new[] { new { text = JsonSerializer.Serialize(data) } } } },
            generationConfig = new { temperature = 0.15, responseMimeType = "application/json", responseJsonSchema = schema, maxOutputTokens = 4096 }
        }, token);
        var reply = JsonSerializer.Deserialize<TutorReply>(json, JsonSerializerOptions.Web);
        if (reply == null || string.IsNullOrWhiteSpace(reply.Text) || reply.Text.Length > 1600 ||
            reply.SourceLines == null || reply.SourceLines.Length > 200 ||
            reply.SourceLines.Any(i => i < 1 || i > request.Lines.Count || string.IsNullOrWhiteSpace(request.Lines[i-1])) ||
            (reply.Result == "unsupported" ? reply.SourceLines.Length != 0 :
                reply.SourceLines.Length == 0 || !(turn.Action switch {
                    "grade" => reply.Result is "correct" or "retry",
                    _ => reply.Result == "answer"
                }))) throw new InvalidDataException();
        // Never expose a generated solution while the student is still trying.
        if (turn.Action == "hint" || reply.Result == "retry")
        {
            var line = reply.SourceLines.FirstOrDefault();
            if (line == 0) return reply;
            var clue = turn.Language switch
            {
                "Roman Urdu" => $"Line {line} par ghaur karein. Sawaal ka aham lafz dhoond kar apne alfaaz mein koshish karein.",
                "Urdu" => $"سطر {line} پڑھیں۔ اپنے الفاظ میں جواب دیں۔",
                _ => $"Look at line {line}. Find a key word from the question. Try saying the idea in your own words."
            };
            return reply with { Text = clue };
        }
        return reply;
    }

    private async Task<HttpResponseMessage> SendAsync(byte[] body, CancellationToken token)
    {
        for (var attempt = 0; ; attempt++)
        {
            using var message = new HttpRequestMessage(HttpMethod.Post,
                $"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent")
            {
                Version = System.Net.HttpVersion.Version20,
                VersionPolicy = HttpVersionPolicy.RequestVersionOrLower,
                Content = new ByteArrayContent(body)
            };
            message.Content.Headers.ContentType = new("application/json");
            message.Headers.Add("x-goog-api-key", key);
            try
            {
                return await client.SendAsync(message, token);
            }
            catch (OperationCanceledException e) when (attempt < 2 &&
                !token.IsCancellationRequested && e.InnerException is TimeoutException &&
                client.Timeout == Timeout.InfiniteTimeSpan)
            {
                // Only ConnectTimeout can expire independently of our shared deadline.
                await Task.Delay(300 * (attempt + 1), token);
            }
            catch (HttpRequestException e) when (attempt == 0 &&
                e.HttpRequestError is HttpRequestError.NameResolutionError or HttpRequestError.SecureConnectionError)
            {
                // Only retry before HTTP delivery. A slow response may already
                // have used quota and must not trigger a second generation.
                await Task.Delay(300, token);
            }
        }
    }
}
