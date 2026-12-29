# Eye Lab handoff

Newest entry first. Read with `git log` at session start.

# Desktop app: control window on the overlay helper (2026-12-29)

## Where we are - committed and pushed to `main`, released as v3.0.0 on 2026-12-29; no test suite
- The user asked for a very simple desktop app, in the web look, to apply the filters and tune them
  with sliders. It is the existing overlay helper with a control window added, not a second app:
  same bundle id, URL scheme, server and release zip name, so the website keeps working.
- New `overlay/Controls.swift` (SwiftUI window), `overlay/Resources/` (Figtree variable font with
  its OFL licence, `AppIcon.icns`); `main.swift` app section reworked (capture starts and stops with
  the mode instead of the app quitting; permission problems show as a card in the window instead of
  an alert that quit). Info.plist is version 3.0; `/status` reports version 3.
- Verified by running the built app with `--no-capture`: window drawn to PNG in all three modes and
  the permission state and looked at; window resizes when the mode changes; server GET/POST, clamping,
  bad origin 403; off keeps the hand-opened app running; `--state` path and link launch stay
  windowless and quit on mode 0.
- Real capture ran on the user's Mac after `tccutil reset ScreenCapture com.mateolarrea.eyelab.overlay`
  cleared the stale permission entry (the toggle looked on but belonged to the old build); the app
  logged filter time and the user moved the sliders. Not verified by me: that the control window
  floats above the overlay unfiltered (no screenshot access), and multi-display.

- v3.0.1 (2026-12-29): Project Prakash, on macOS 15 Sequoia, reported that dragging a slider moved
  the whole window. Cause: `isMovableByWindowBackground`, which on 15 wins over the SwiftUI drag
  (it did not on the user's newer macOS). Now off; the title bar strip still moves the window.
  Not verified on Sequoia: no such machine here.

## What is next
1. Project Prakash installs v3.0.1 (was v3.0.0) from the release link; watch for feedback.
2. No Developer ID on this Mac (only Apple Development), so the app is not notarized: first open needs Open Anyway.
3. Open question for the user: rename the bundle to plain "Eye Lab"? It would change the download
   link the website uses and the name in System Settings, so it was left as "Eye Lab Overlay".

# Iris: bottom-right button, context block, data tools and charts (2026-10-09)

## Where we are - `main` at `e791c4b`, pushed; server deployed to Vercel and web synced into MLF-Web (`6099acc`) on 2026-10-09; no test suite, web and server typecheck and build pass
- Ask Iris left the top bar; it is a navy pill fixed at the bottom right of Home
  (`web/src/iris/AskIris.tsx`, rendered from `App.tsx` outside the filtered stage, Home only).
- Iris server (`iris-server/lib/iris.ts`): prompt rewritten in sections (scope and safety, how to
  talk and teach, when to use tools, how to read the data honestly, challenges, app map, per-game
  meaning of each number, research). Tools now: open_game, open_page (home, progress, Settings
  tabs, calibrate), set_filter, set_filter_params, set_whole_screen, set_setting, get_progress
  (optional game key), show_chart, export_data. `api/iris.ts` accepts `{messages, context}` and
  appends the context as a second system block after the cached prompt.
- Web client (`web/src/lib/iris.ts`): sends a "Right now" context with every request (date, player,
  screen, filter and sliders, settings, today's numbers) and runs the new tools against the stores.
  Bubbles are now `{kind: "text"}` or `{kind: "chart"}`; `iris/ChatChart.tsx` draws the chart.
- `web/src/lib/report.ts` (new, DOM-free): per-game trends (first, latest, best, change, improved,
  days since last, history with compact detail, eye trace stripped), badges (ProgressPage now
  reads the same list), chart series, CSV exports. `LabData` is exported from `lab.ts` for it.
- Verified: `tsc -b` and `vite build` in `web/`, `tsc --noEmit` in `iris-server/`. End to end in
  headless Chromium with a mock Iris server replaying a five-step tool script (get_progress,
  two show_chart calls, set_setting plus set_filter, final text): charts rendered in the chat,
  settings and filter changed, context block updated between rounds, no page errors. Screenshots
  of Home, the chat and the filtered Home afterwards looked right. Not verified: a real Claude
  call with the new prompt and tools (no key used in this session).

## What is next
1. Try real conversations with a key on the live site: "How am I doing?", "Give me a challenge",
   "Test my left eye with Letter E", "Why would High-pass help?", a researcher asking for the CSV.
   Tune the prompt's wobble bands and challenge rules in `iris-server/lib/iris.ts` from what you
   see, then `cd iris-server && vercel deploy --prod` (prompt-only changes need no web deploy).

## Open items / questions
- Effort stays `low` on the server call (CLAUDE.md decision). If the science answers feel thin,
  `medium` is the lever in `iris-server/api/iris.ts`.
- Old Godot desktop builds share the endpoint; they answer the new tools with "Unknown tool",
  and the prompt now describes the web app. Fine while the desktop app stays superseded.
- Ask Iris is hidden during a game (it would sit over answer buttons). Decide whether a smaller
  icon-only version should show in games.
