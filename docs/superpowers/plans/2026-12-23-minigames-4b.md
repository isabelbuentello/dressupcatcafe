# Step 4b: Mini games — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Near their stray, a player taps Play, picks one of four very easy mini games, plays for 5–8 seconds, and earns hearts: good +2, okay +1, and half a heart more in the stray's favourite game.

**Architecture:** The games run on the player's screen and only report "good", "okay" or "miss". The server hands out a one-use token when a game starts. It accepts one result per token, only after the game's minimum time, and only within 12 studs of the stray. Then it looks up the hearts itself. The server rules are pure functions in `RescueRules`. Grading a game (blink timing, hits, toss position) is pure too, in a new shared `MiniGameRules`. Both are unit tested. The games are flat 2D panels, so they look the same on a phone.

**Tech Stack:** Roblox Luau, ModuleScripts, RemoteEvent/RemoteFunction, `HttpService:GenerateGUID`, TweenService, ScreenGui. Unit tests use the harness in `ServerStorage.UnitTest`.

**Spec:** `docs/superpowers/specs/2026-12-23-rescues-design.md`, section "Mini games (4b)", plus "Remotes", "Proposed numbers" and "Testing". Also `docs/PROJECT.md` 4.6, 6 and 9.

## Global Constraints

- Every repo file mirrors a Studio script. Edit both together, and after every edit compare the Studio source length and line count with the repo file (CLAUDE.md).
- The server decides hearts. A client sends only `StartMiniGame(gameId)` and `EndMiniGame(token, result)`, where result is exactly `"good"`, `"okay"` or `"miss"`. Check types and the shared rate limit (`EconomyService.allowRequest`) on every request (6.1).
- Hearts exactly: good +2, okay +1, miss 0. The favourite game adds +0.5 to a good or okay result (so a good slow blink with a Shy cat is 2.5). Hearts are capped at the stray's max and move in 0.5 steps.
- Favourites exactly: Shy → slow blink, Chaotic → feather wand, Clingy → chin scratches, Lazy → treat toss, Curious → every game counts.
- The favourite is never shown plainly. It is learnt from the hint and the stray's act. After a favourite result the hearts sparkle, and the result line says the cat loved it.
- After every accepted result there is a 10 s wait before the next game. A result is accepted only once per token, only after the game's minimum time, and only within 12 studs (`CLOSE_DISTANCE`).
- The games are very easy on purpose: all timings and zones live in `RescueConfig.MiniGames` and are generous. Treat toss uses no real treat.
- Text: the stray is "they" (its gender is not known until it's won over). Words "boy"/"girl" are not used here.
- UI: shop style (cream panels, pink actives, FredokaOne), `ZIndexBehavior = Sibling`, buttons at least 36 px, nothing off screen on an iPhone 7 (667×375). The game panels sit above the actions column (`RescueGui` DisplayOrder 5).
- **Decided (4.6):** a stray never leaves because the player was slow, and a missed game costs nothing.
- The user runs all git commands. Run tasks back to back while checks pass; the user tests the finished feature. Stale playtests: stop, wait, confirm the source, restart.

## Review Focus

1. **Closing the picker or a game halfway.** Nothing is sent, no hearts, no wait, and Play works again at once. Covered in Task 3 Step 4 (b).
2. **Replaying or spamming a result.** The same token sent twice, an old token after a new game started, or many `EndMiniGame` calls in a row give hearts only once. Covered in Task 1 (`a result is accepted once and starts the wait`, `start gives a token and replaces an open one`) and Task 2 Step 3 (c).
3. **The stray fills up during a game.** It can reach full hearts while a game is open, from being calm or from another source. The result is accepted with 0 hearts gained, no error, and the naming card opens as usual. Covered in Task 1 (`hearts cap at the max`) and Task 2 Step 3 (e).
4. **Walking away mid-game.** The result is refused with "Too far away", nothing changes, and no wait starts. Covered in Task 1 (`early, far, wrong token, or unknown result changes nothing`) and Task 2 Step 3 (d).
5. **Phone.** Every game is finishable with taps on an iPhone 7 screen, buttons are at least 36 px, and nothing is clipped. Covered in Task 3 Step 5.

---

## File map

| Repo file | Studio | Responsibility |
|---|---|---|
| `src/shared/RescueConfig.luau` | ReplicatedStorage.RescueConfig | + `GAME_WAIT`, `GAME_HEARTS`, `FAVOURITE_BONUS`, `GAME_ORDER`, `MiniGames`, `Favourites` |
| `src/shared/MiniGameRules.luau` (new) | ReplicatedStorage.MiniGameRules | Pure grading: `gradeBlink`, `gradeHits`, `gradeToss` |
| `src/server/RescueRules.luau` | ServerScriptService.RescueRules | + `miniGameHearts`, `tryStartGame`, `tryFinishGame` |
| `src/server/RescueService.luau` | ServerScriptService.RescueService | Game session per player, the two remotes, the `"game"` update, debug `"game"` hook |
| `src/server/CafeServer.server.luau` | ServerScriptService.CafeServer | Creates `StartMiniGame` (RemoteFunction) and `EndMiniGame` (RemoteEvent) |
| `src/client/MiniGames.luau` (new) | StarterPlayerScripts.MiniGames (ModuleScript) | The picker and the four games |
| `src/client/RescueClient.client.luau` | StarterPlayerScripts.RescueClient | Play button, wait countdown, result line, heart sparkle |
| `tests/cases/RescueRules_Test.luau` | ServerStorage.UnitTest.Cases.RescueRules_Test | + 8 mini game rule tests |
| `tests/cases/MiniGameRules_Test.luau` (new) | ServerStorage.UnitTest.Cases.MiniGameRules_Test | 3 grading tests |

**Ruling (builder's call):** the spec names `MiniGames.client.luau`, a LocalScript. This plan makes it a ModuleScript that `RescueClient` requires instead. RescueClient already knows whether the player is near the stray, so the Play button belongs there, and one script owns the screen. If this is wrong, it's a file rename and a few lines.

Test command for every task: a Play run's Output ends with `[SUMMARY] N run, N passed, 0 failed` (the `UnitTestRunner` runs the suite at Play), plus the task's Studio checks written to `<workspace>/task-N-studio-run.txt` as PASS/FAIL lines.

---

### Task 1: Config, grading and server rules, with unit tests

**Files:**
- Modify: `src/shared/RescueConfig.luau`, `src/server/RescueRules.luau`, `tests/cases/RescueRules_Test.luau`
- Create: `src/shared/MiniGameRules.luau`, `tests/cases/MiniGameRules_Test.luau`

**Interfaces:**
- Produces (config, all Proposed):
  - `RescueConfig.GAME_WAIT = 10`
  - `RescueConfig.GAME_HEARTS = { good = 2, okay = 1, miss = 0 }`
  - `RescueConfig.FAVOURITE_BONUS = 0.5`
  - `RescueConfig.GAME_ORDER = { "Blink", "Feather", "Toss", "Scratch" }`
  - `RescueConfig.Favourites = { Shy = "Blink", Chaotic = "Feather", Clingy = "Scratch", Lazy = "Toss", Curious = "Any" }`
  - `RescueConfig.MiniGames[id]` has `title`, `blurb` (one short line for the picker) and `minSeconds`, plus the game's own timings:
    - `Blink`: title "Slow blink", `minSeconds = 1.5`, `blinkAfter = {1.5, 3}` (seconds of holding before the cat blinks back), `good = 1`, `okay = 2`, `length = 8`.
    - `Feather`: title "Feather wand", `minSeconds = 3`, `hitsNeeded = 3`, `circle = 0.32` (radius as a share of the play area), `lockout = 0.6`, `length = 8`.
    - `Toss`: title "Treat toss", `minSeconds = 0.5`, `period = 2.4` (one sweep there and back), `green = 0.15`, `yellow = 0.3` (half-widths around 0.5), `length = 6`.
    - `Scratch`: title "Chin scratches", `minSeconds = 4`, `spots = 3`, `glow = 1.5`, `gap = 0.5`.
- Produces (shared, pure): `MiniGameRules.gradeBlink(secondsAfterBlink: number) -> "good" | "okay" | "miss"`; `MiniGameRules.gradeHits(hits: number, needed: number) -> result`; `MiniGameRules.gradeToss(position: number) -> result` (position 0–1).
- Produces (server, pure). A session is the plain table `{ game = { token, gameId, startedAt }?, nextGameAt = number }`.
  - `RescueRules.miniGameHearts(gameId: string, result: string, personality: string) -> (number, boolean)` returns the hearts and whether it was the favourite.
  - `RescueRules.tryStartGame(session, stray, gameId, now, distance, token) -> (boolean, string?)`. Reasons: "No stray", "Already full", "Unknown game", "Too far away", "Too soon". On success it sets `session.game`, replacing any open one.
  - `RescueRules.tryFinishGame(session, stray, token, result, now, distance) -> (gained: number?, reason: string?, favourite: boolean?)`. Reasons: "No game", "Wrong game", "Unknown result", "Too quick", "Too far away". On success it adds hearts (capped), clears `session.game`, and sets `session.nextGameAt = now + GAME_WAIT`. `gained` is the hearts actually added after the cap.

- [ ] **Step 1: Write the failing tests**

In `RescueRules_Test`, using a Common stray `{ rarity = "Common", personality = "Shy", hearts = 1, ... }` and a fresh session `{ nextGameAt = 0 }`:

```lua
"mini games: good 2, okay 1, miss 0"          -- miniGameHearts("Toss","good","Shy") == 2,false ; okay 1 ; miss 0
"mini games: favourite adds half a heart, not on a miss"
                                              -- ("Blink","good","Shy") == 2.5,true ; ("Blink","okay","Shy") == 1.5,true ; ("Blink","miss","Shy") == 0,false
"mini games: curious likes every game"        -- every id in GAME_ORDER, "good", "Curious" == 2.5,true
"mini games: start refused without a stray, when full, unknown game, far, or during the wait"
                                              -- nil stray "No stray"; hearts 5 "Already full"; "Dance" "Unknown game"; distance 12.5 "Too far away";
                                              -- nextGameAt = 20, now 19 "Too soon"; each leaves session.game nil
"mini games: start gives the token and replaces an open one"
                                              -- start "A" then "B": session.game.token == "B"; finishing with "A" -> nil, "Wrong game"
"mini games: a result is accepted once and starts the wait"
                                              -- start at 100 with "T"; finish "T","good" at 102 -> 2 ; hearts 3 ; nextGameAt 112 ;
                                              -- finish "T" again -> nil, "No game" ; hearts still 3
"mini games: early, far, wrong token, or unknown result changes nothing"
                                              -- Scratch started at 100: finish at 103 "Too quick"; distance 13 "Too far away"; "X" "Wrong game";
                                              -- "great" "Unknown result"; hearts, session.game and nextGameAt unchanged each time
"mini games: hearts cap at the max"           -- hearts 4.5 of 5, Shy, Blink good -> gained 0.5, hearts 5
```

New `MiniGameRules_Test`:

```lua
"blink: within 1 s good, 2 s okay, later miss"  -- 0 good, 1 good, 1.01 okay, 2 okay, 2.01 miss
"hits: all good, some okay, none miss"           -- (3,3) good, (2,3) okay, (1,3) okay, (0,3) miss, (5,3) good
"toss: green good, yellow okay, outside miss"    -- 0.5 good, 0.35 good, 0.65 good, 0.34 okay, 0.2 okay, 0.8 okay, 0.19 miss, 0 miss, 1 miss
```

- [ ] **Step 2: Run them and watch them fail**

Push both test modules to Studio, Play, and read Output. Expected: the 11 new cases fail or error (missing functions, missing module), and the 47 old tests pass.

- [ ] **Step 3: Implement the config, `MiniGameRules` and the three `RescueRules` functions**

`tryFinishGame` checks in this order: a game is open ("No game"), the token matches ("Wrong game"), the result is one of the three ("Unknown result"), enough time has passed ("Too quick"), the player is close enough ("Too far away"). A full stray is not a refusal: it gains 0.

- [ ] **Step 4: Run the suite**

Expected: `[SUMMARY] 58 run, 58 passed, 0 failed`.

---

### Task 2: The server side — remotes, session, updates

**Files:**
- Modify: `src/server/CafeServer.server.luau` (remote list), `src/server/RescueService.luau`

**Interfaces:**
- Consumes: Task 1's `tryStartGame`, `tryFinishGame`, `RescueConfig.GAME_WAIT`.
- Produces:
  - `Remotes.StartMiniGame` (RemoteFunction): `(gameId)` returns `{ ok = true, token = string, gameId = string }` or `{ ok = false, reason = string }`.
  - `Remotes.EndMiniGame` (RemoteEvent): `(token, result)`.
  - `StrayUpdate` `{ kind = "game", ok, reason?, result?, gained?, favourite?, wait? }` goes to the owner after every `EndMiniGame`. When hearts change, the usual `"hearts"` (and `"ready"`) updates follow through the existing `heartsChanged`.
  - `RescueDebug:Invoke("game", player)` returns the session (for checks).

- [ ] **Step 1: Write the Studio check script first**

A Server-side script that runs against the live session and writes PASS/FAIL lines to `<workspace>/task-2-studio-run.txt`. Run it before the remotes exist. Expected: error, `StartMiniGame` missing.

- [ ] **Step 2: Implement**

- The session lives in the per-player `newState` as `game = nil, nextGameAt = 0`. It is never saved, so a rejoin starts fresh.
- Distance is from the character to the stray's spot, measured flat, the same way as treats.
- The token is `HttpService:GenerateGUID(false)`.
- Both handlers start with `type` checks and `EconomyService.allowRequest`.
- A refused or malformed `EndMiniGame` still answers with `{ kind = "game", ok = false, reason }`, so the client can close its panel. The only exception is a malformed call that fails the type checks, which gets no answer.

- [ ] **Step 3: Run the checks in a Play session**

With a debug-spawned Shy stray, the character teleported 6 studs from it, and hearts set to 1:
- (a) Start "Blink" gives a token. Finishing with "good" after 1.6 s gives `gained 2.5, favourite true`, hearts go to 3.5, and the client gets `"game"` then `"hearts"`.
- (b) Starting again at once gives "Too soon". After 10 s it gives a token.
- (c) The same token sent 5 times in a row gains hearts only once.
- (d) Teleport 20 studs away and finish: "Too far away". Hearts and the session are unchanged.
- (e) Set hearts to 4.5 on a Common stray, start "Toss", and finish "good": gained 0.5, then `"ready"` arrives.
- (f) `StartMiniGame` with `nil`, `5`, `{}` and `"Dance"`, and `EndMiniGame` with `nil`, a table, a 5000-character string, or a `"great"` result: no errors, nothing changes.

Expected: all PASS, no errors in Output, and the suite still 58/58.

---

### Task 3: The client — Play button, picker and four games

**Files:**
- Create: `src/client/MiniGames.luau`
- Modify: `src/client/RescueClient.client.luau`

**Interfaces:**
- Consumes: Task 2's remotes and the `"game"` update, `RescueConfig.MiniGames`, `MiniGameRules`, `CatConfig.Coats` (for the cat face colour).
- Produces:
  - `MiniGames.pick(parent: ScreenGui) -> string?` yields until a game is picked or the picker is closed.
  - `MiniGames.play(gameId: string, parent: ScreenGui, coat: string) -> string?` yields until the game ends and returns a result, or nil if it was closed.

- [ ] **Step 1: Write the client check script first**

A Client-side script that checks the GUI layout:
- the Play button shows only when near the stray and it isn't ready;
- the picker lists four cards in `GAME_ORDER` order;
- every button is at least 36 px;
- every panel fits inside the screen.

Run it before the module exists. Expected: FAIL, no Play button.

- [ ] **Step 2: Build `MiniGames`**

The panel is one cream card (max 520×320, 0.94×0.9 scale, like the naming card) with a title, a one-line instruction, and a Close button. A simple 2D cat face (head, ears, eyes, nose) in the stray's coat colour is used by Slow blink and Chin scratches.

- **Picker:** four cards, each with the title and blurb. There is no favourite marker.
- **Slow blink:** a big "Hold to close your eyes" button. After `blinkAfter` seconds of holding, the cat's eyes close slowly and the line says "They blinked back!". Release is graded by `gradeBlink(seconds since the blink)`. Letting go before the blink just reopens your eyes; you can hold again. The game is a miss at `length` or 2 s after the blink.
- **Feather wand:** a feather drifts on a slow looping path, and a large pounce circle sits in the middle. Tapping anywhere in the play area (or a "Pounce!" button) counts as a hit when the feather is inside the circle. Every tap starts a `lockout`. The game ends at `hitsNeeded` hits or at `length`, graded by `gradeHits`.
- **Treat toss:** a marker sweeps along a bar with green and yellow zones drawn from the config. One tap stops it, graded by `gradeToss`. No tap by `length` is a miss.
- **Chin scratches:** three spots on the face (left cheek, chin, right cheek) glow one at a time, each for `glow` with a `gap` between. Tapping a glowing spot is a hit and a soft "purr" pop. Graded by `gradeHits` after the third spot.
- Each game ends with a short result face for 1 s: "Good!", "Okay!" or "Missed — that's fine!". Then it returns.

- [ ] **Step 3: Wire it into `RescueClient`**

- Add a "Play" button to the actions column, above Give treat. The column grows to fit four buttons.
- The Play button is visible on the same rule as Give treat. During the wait it reads "Play (7)", counting down, and is disabled.
- On a click: `pick`, then `StartMiniGame`, then `play`, then `EndMiniGame` with the result. If the game is closed, nothing is sent.
- On `"game"`:
  - ok: a corner banner says "+2 ♥", or "+2.5 ♥ They loved that!" with a sparkle burst on the hearts billboard for a favourite.
  - not ok: show the reason.
- The existing `"hearts"` and `"ready"` updates do the rest.
- The Play button hides while the naming card is open.

- [ ] **Step 4: Playtest on the computer**

Use real clicks (`user_mouse_input`; Slow blink with mouse down, wait, mouse up):
- (a) Play each of the four games once with a good result. Hearts rise by the expected amount, and the favourite game shows the "loved that" line and sparkle.
- (b) Close the picker, and close a game halfway: nothing is sent, and Play works at once.
- (c) Play a deliberately missed game: the gentle miss line shows, and hearts are unchanged.
- (d) The wait countdown shows and ends.
- (e) A game that fills the hearts opens the naming card.

- [ ] **Step 5: Playtest on an iPhone 7 screen**

Use the device simulator, following the rbx-device-simulator-lua skill's before and after steps. Screenshot the picker and each game. Expected: nothing is clipped, every button is at least 36 px, and taps work. Then put the simulator back exactly as it was.

Expected overall: the Step 1 check script passes, all playtest items pass, there are no errors in Output, and the suite is 58/58.

---

### Task 4: Full checks and docs

**Files:**
- Modify: `docs/PROJECT.md`, `docs/TECHNICAL-CHOICES.md`, `docs/DESIGN-CHOICES.md`, `README.md`

- [ ] **Step 1: Run the full check**

Run the suite (58/58) and check the console for errors. Compare the Studio source length and line count of every changed or new script with its repo file. Play one full rescue end to end, using sneaking, a treat and two mini games, then name the cat.

- [ ] **Step 2: Update the docs**

- `PROJECT.md`:
  - status row 4b;
  - tick "Mini games raise the meter" in 4.6, and update its "not built yet" line;
  - 6.4 remotes: `StartMiniGame`, `EndMiniGame`, and the `"game"` update;
  - the files table: `MiniGameRules` and `MiniGames`;
  - known issues as needed.
- `TECHNICAL-CHOICES.md`: one-use game tokens and server-side hearts.
- `DESIGN-CHOICES.md`: very easy games, a hidden favourite, and a missed game costing nothing.
- `README.md`: the status line.
