// ============================================================================
// NeuroScript AI: Source-grounded lesson validation
// File: server/NeuroScriptProxy/Services/SourceSupport.cs
//
// Conservative lexical source-support check. It verifies that at least one
// meaningful word in a generated node/card appears in its cited source lines.
// This is a small offline guard, not semantic grounding and not a confidence
// score. It runs after schema and citation-range validation.
// ============================================================================

using System.Text.RegularExpressions;

namespace NeuroScriptProxy.Services;

public static class SourceSupport
{
    private static readonly HashSet<string> StopWords = new(StringComparer.OrdinalIgnoreCase)
    {
        "the", "and", "for", "are", "but", "not", "you", "all", "can", "had", "her", "was",
        "one", "our", "out", "has", "his", "how", "its", "may", "new", "now", "old", "see",
        "two", "who", "did", "get", "let", "put", "say", "she", "too", "use", "what", "when",
        "where", "which", "with", "this", "that", "these", "those", "from", "they", "them",
        "their", "there", "then", "than", "into", "about", "does", "explain", "means", "term",
    };

    public static IReadOnlyList<string> ContentWords(string text) =>
        Regex.Matches(text.ToLowerInvariant(), @"[\p{L}\p{N}]{3,}")
            .Select(m => m.Value)
            .Where(word => !StopWords.Contains(word))
            .Distinct()
            .ToList();

    /// <summary>
    /// True when the generated text shares at least one content word with the
    /// lines it cites. Text with no extractable content words is not rejected
    /// because the lexical check cannot judge it.
    /// </summary>
    public static bool IsSupported(string text, IReadOnlyList<int> sourceLines, IReadOnlyList<string> lines)
    {
        if (sourceLines.Count == 0 || lines.Count == 0) return false;
        var words = ContentWords(text);
        if (words.Count == 0) return true;

        var cited = string.Join(" ", sourceLines
            .Where(n => n >= 1 && n <= lines.Count)
            .Select(n => lines[n - 1]))
            .ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(cited)) return false;
        return words.Any(word => cited.Contains(word, StringComparison.Ordinal));
    }
}
