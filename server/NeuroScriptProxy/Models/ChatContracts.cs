// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: server/NeuroScriptProxy/Models/ChatContracts.cs
//
// Request and reply records for POST /api/v1/chat.
// ============================================================================

using System.Text.Json.Serialization;

namespace NeuroScriptProxy.Models;

public record ChatMessageDto(
    [property: JsonPropertyName("role")] string Role,
    [property: JsonPropertyName("content")] string Content
);

public record ChatRequest(
    [property: JsonPropertyName("messages")] List<ChatMessageDto> Messages,
    [property: JsonPropertyName("profile")] string? Profile,
    [property: JsonPropertyName("language")] string? Language,
    [property: JsonPropertyName("clientVersion")] string? ClientVersion
)
{
    public bool Valid(out string error)
    {
        if (Language is not (null or "" or "English" or "Roman Urdu" or "Urdu"))
        {
            error = "Language must be English, Roman Urdu or Urdu.";
            return false;
        }
        if (Messages is not { Count: > 0 and <= 40 })
        {
            error = "Send between 1 and 40 messages.";
            return false;
        }
        long total = 0;
        foreach (var message in Messages)
        {
            if (message == null || message.Content is null || message.Role is not ("user" or "assistant")
                || message.Content.Length > 16000)
            {
                error = "Each message must use role user or assistant and be at most 16000 characters.";
                return false;
            }
            total += message.Content.Length;
        }
        if (total > 60000)
        {
            error = "The conversation is too long. Start a new chat.";
            return false;
        }
        error = "";
        return true;
    }
}

public record ChatReply(
    [property: JsonPropertyName("reply")] string Reply,
    [property: JsonPropertyName("provider")] string Provider
);
