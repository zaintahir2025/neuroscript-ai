# ADR-003: Five-Box Leitner Review Scheduler

## Status

Accepted

## Date

2026-10-28

## Context

The app includes flashcard review for university students with dyslexia, ADHD, or autism. The initial project scope provides profile-based defaults, but no student evaluation has established that a particular review schedule or queue size works better for any group. The scheduler therefore implements predictable rules and does not claim an educational or clinical benefit.

## Decision

Use a deterministic Dart implementation of a five-box Leitner scheduler in `lib/services/leitner_scheduler.dart`.

- Correct answers advance a card by one box, up to box 5.
- Incorrect answers return a card to box 1.
- The configured intervals are 1, 3, 7, 14, and 30 days for boxes 1–5.
- Due cards are ordered before new cards; future-due cards are not included in the current queue.
- The default queue limit is five cards for the ADHD profile and ten for the other profiles. A caller may supply a custom limit.
- The scheduler accepts a `Clock` dependency so tests can control time.

These are application rules, not an evidence-based mapping from a diagnosis to an ideal review schedule. Students can have different preferences and should be able to change profiles.

## Consequences

The fixed intervals and limits are straightforward to test and use consistently offline. The rules do not adapt to an individual student's demonstrated recall, and a queue limit does not remove overdue cards from the stored review state. The impact on study habits and learning is NOT MEASURED YET.

## Alternatives considered

More adaptive scheduling methods were outside the current implementation scope. Any future change should be compared against the current behavior, evaluated with appropriate data, and documented without claiming benefit beyond the evidence.
