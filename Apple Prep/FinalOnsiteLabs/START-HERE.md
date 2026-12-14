# Final onsite labs (Apple ads, senior SWE)

Three fresh labs for the final onsite on **Wed Dec 16, 4:00 pm CT**. The loop is behavioral + system design, so these are a coding warm-up, not a new subject. All three are about ads, and two of them are your **R · Event retries** story in code, which also helps in the design round.

**Open:** in Xcode, File → Open → this folder's `Package.swift`. Set the destination to **My Mac**. Press **⌘U** to run the tests, and use the Test navigator (⌘6) to see what passes. Terminal works too: `swift test`.

**Rules:** talk out loud the whole time. Don't open `Solutions/` until your timer ends.

| When | Lab | Time | What it is |
|---|---|---|---|
| **Tue 15, morning** | **A · Ad event pipeline** (`Sources/AdEventPipeline`) | 45 min timed + 15 min review | Debug-and-fix mock, like the November Lab 4, but an ads event queue: launch crash, lost events, duplicate counts, a bad retry policy and a data race |
| **Tue 15, afternoon** | **B · Ads coding** (`Sources/AdsCoding`) | ~40 min | Three short problems: frequency cap (sliding window), LRU cache with a TTL, top-k campaigns by clicks |
| **Wed 16, morning** | **C · Retry warm-up** (`Sources/RetryWarmup`) | ~20 min | Write an async `withRetry` with backoff, jitter and cancellation. A light warm-up, nothing new |

## Lab A: Ad event pipeline (45-minute mock)

The "interviewer" says:

> "This queues ad impressions and clicks on the device and sends them as `PUT /events/{id}`. Billing depends on these counts. This week: the app **crashes on first launch**; finance says **some events are missing** and **some are counted twice**; the backend team says we **hammer them with retries**, even for bad requests; and we see **random crashes** under load. The requirements are in the comments. Can you take a look and make the tests pass?"

| Min | Do |
|---|---|
| 0–5 | Read the requirement comments in `EventQueue.swift` and `EventStore.swift` (that's "asking the interviewer"). ⌘U. **The test run crashes.** Why? |
| 5–12 | Fix the launch crash (`EventStore`). ⌘U again: now you get real failures. List every bug you can see before fixing more. |
| 12–30 | Fix delivery and the retry policy, one test suite at a time (suites 1–3). |
| 30–38 | Fix suite 4, the concurrency test. **Before the fix it crashes the whole test process**; that's the race. |
| 38–45 | Recap out loud: each bug as **symptom → cause → fix → test**. Then: "With more time I'd add jitter, batch sends, cap the queue size, and add a duplicate-rate metric." |

There are **8 bugs**. The solution's header comment lists them.

## Lab B: Ads coding (~40 min)

For each one: restate the problem, give your approach and its complexity, code it, run its tests, and name an edge case before looking.

1. **B1 · Frequency cap** (≈10 min): show a campaign at most N times in any rolling window.
2. **B2 · LRU + TTL cache** (≈20 min): O(1) `get`/`put`, with entries that expire. The classic is a dictionary plus a doubly linked list.
3. **B3 · Top campaigns** (≈10 min): top k by clicks, ties broken alphabetically. Say the O(n log k) heap version even if you write the sort.

## Lab C: Retry warm-up (~20 min, Wednesday morning)

Write `withRetry` in `Retry.swift`. Say each rule out loud as you write it: retry only retryable errors, exponential backoff with a cap, jitter, no wait after the last attempt, stop on cancellation. Then stop. Don't start anything new on interview day.

## The November labs (`../DebugLabs`)

Skip them. They trained the Xcode debugging round (Memory Graph, Instruments, lldb), and that round is done. If you finish everything above and want more, redo **Lab 3, scenarios 1–3** (reading a crash, index out of range, a data race with Thread Sanitizer) from a clean copy. That takes about 20 minutes.

## Resetting a lab

Each lab is two folders: `Sources/<Lab>` (your work) and `Tests/<Lab>Tests`. Before you start, duplicate this folder in Finder (⌘D) as your reset button.
