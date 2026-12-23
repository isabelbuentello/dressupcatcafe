# Owner's Technical Choices

This page records the technical and engineering decisions the project owner made, and why each one matters for performance, reliability, or keeping the project healthy. It is the technical companion to `DESIGN-CHOICES.md`, which covers gameplay and product decisions.

Each entry says whether the owner **chose** it (picked between options or asked for it) or **approved** it (accepted a proposal as part of a design they signed off). Section 6 of `docs/PROJECT.md` has rules that are not marked as the owner's decisions, so they are not listed here.

Last updated: 2026-12-22.

---

## Performance

### Customers are planned by the server and drawn by each player's device
**Chose,** 2026-12-22, after asking what other Roblox games do and what holds up best with everything planned later.

- The server decides each customer visit ahead of time: when it arrives at the register, whether it sits down, and for how long.
- It pays the coins at that moment and sends a small message to every player.
- Each player's device builds the figure and walks it in time with the server's clock (`workspace:GetServerTimeNow()`).

**Why it matters:**
- **Network cost.** When the server moves a part, every change in position is sent to every player many times a second. With 6 cafes, several customers each, and cats on top, that adds up. A message per visit is almost free in comparison.
- **Smoothness.** Movement drawn on the player's own device has no network lag, so it never looks steppy on a weak connection.
- **Phones.** Each device skips cafes more than 150 studs from its camera, so a phone only draws what its player can actually see.
- **Money stays safe.** The figures are only for show. The server alone decides how many coins a sale pays, so a modified client can't fake sales.

**Considered and rejected:**
- The server moving the customers itself. That's simpler, but it costs bandwidth and gets steppy as the server fills up.
- A timer paying every minute, with customers as decoration. The "$" pop wouldn't match the real coins.

**Follow-up:** the cats still move on the server today, which has the same cost. The plan is to move them to the same pattern before rescues (step 4) raise the cat count, if a full-server test shows it's needed.

### One shared ground, built once
**Chose,** 2026-12-22, during the first two-player test.

One large round part under all 6 cafe slots, which stand in a ring around the rescue park (since step 4a). It's built once when the server starts and sized from `CAFE_RING_RADIUS` and `CAFE_SIZE`, so it still fits if those numbers change. Its top sits 0.05 studs below the cafe floors.

**Why it matters:**
- One part instead of many tiles is cheaper to draw and to send to players.
- Sitting just below the floors prevents flickering where two surfaces overlap.
- Because it's built from config values, it can't drift out of step with the cafe layout.

### Stray acts are drawn on the player's screen only
**Chose,** 2026-12-23, step 4a.

The little act a stray does every 3 to 5 seconds (chasing a leaf, flopping over) is played by the player's own script, by moving the drawn cat between poses. The server never hears about it.

**Why it matters:**
- No network traffic, however many players are rescuing at once.
- The server's idea of where the stray sits never changes, so sneaking, hearts and spooking work exactly as before.
- Acts only play within 60 studs of the player, so a stray nobody is watching costs nothing.

### Mini games run on the player's screen
**Chose,** 2026-12-23, step 4b.

A mini game is played entirely by the player's own script: the close-up camera, the feather, the pretend treat, the glowing spots, and the poses of the drawn cat. Anything between the camera and the play area (a dumpster, a car, a tree, another player) is hidden on that player's screen only and comes back when the game ends.

**Why it matters:**
- Taps feel instant, with no round trip to the server.
- The server sends nothing while a game is played. It hears only "start" and the result.
- Hiding props only on one screen never changes the world for anyone else.

---

## Reliability and safety

### The server is in charge of all money
**Approved** with the step 3 design, 2026-12-22.

- Clients only ask, "buy item X". The server checks the type, that the item exists, that it isn't already owned, the price and the coins.
- It also limits how often a player can ask: 5 requests every 2 seconds.
- Prices, income and sale amounts are never taken from a client.

**Why it matters:** it blocks the most common Roblox exploit, modified clients sending fake amounts. Every rule was tested with bad and repeated requests.

### Offline earnings are paid exactly once
**Approved** with the step 3 design.

- Time away is read from the save straight after it loads, before anything can overwrite it.
- The offline coins and the new "last seen" time are saved together in one write.
- Away time is capped at 8 hours, and a missing, corrupt or future timestamp counts as no time away.

**Why it matters:** paying twice, or paying a huge amount because of a bad clock, would break the economy. Saving the two values together means they can't get out of step: if a save fails, both roll back.

### Money logic is pure code with unit tests
**Approved** with the step 3a plan, 2026-12-22.

- All the money maths (rates, bonuses, caps, offline pay, buying) lives in one module, `EconomyRules`, that touches nothing else in the game.
- It's covered by 17 unit tests that run inside Studio.
- The test files live in ServerStorage, which players never receive.

**Why it matters:** money bugs are the costliest kind to ship, because players lose progress or the economy breaks. Pure functions can be tested in milliseconds, including edge cases that are hard to reach in a playtest.

### The server decides mini game hearts
**Approved** with the step 4b plan, 2026-12-23.

- A client asks to start a game and gets a one-use token. It then sends that token and only "good", "okay" or "miss".
- The server accepts one result per token, and only after the game's minimum time, within 12 studs, and after the 10-second wait. The server looks up the hearts itself.
- The grading rules live in `MiniGameRules` and the server rules in `RescueRules`, both covered by unit tests. A test also checks that each game's minimum time is shorter than the fastest honest game.

**Why it matters:** a modified client can at most claim "good" in every game, which is no more than a skilled player earns, and it can't skip the waits or repeat a result.

### Built in small, playtested halves
**Approved**, 2026-12-22.

Step 3 is split into 3a (menu, coins, customers, offline) and 3b (furniture), and each one gets playtested before the next. The owner also asked to test each task personally before moving on.

**Why it matters:** the game stays playable at every point, and a bug gets found close to the change that caused it.

---

## Repository and workflow

### A repo of its own
**Chose,** 2026-12-22.

The project got its own git repository, instead of living inside one that covered the whole home folder.

**Why it matters:** the old setup could have pushed private files, such as SSH keys and shell history, to GitHub with one careless `git add .`. Now git can only see the project's own files.

### A layout that mirrors Studio
**Chose,** 2026-12-22.

- `src/server/` maps to ServerScriptService.
- `src/client/` maps to StarterPlayerScripts.
- `src/shared/` maps to ReplicatedStorage.
- Documentation lives in `docs/`.

**Why it matters:** anyone can tell where a file lives in the game from its path, and new scripts have an obvious home. The layout is also what tools like Rojo expect, if the project adopts one later.

### What gets committed
**Chose,** 2026-12-22.

- `CLAUDE.md` (local AI-tool instructions) is ignored.
- The `.rbxl` place file isn't committed. The `.luau` scripts are the source of truth.

**Why it matters:** it keeps the repo to project content only. Binary place files can't be compared between versions and bloat the history.

### A branch per build step
**Chose,** 2026-12-22.

Each step is built on its own branch (for example `step-3a-economy`) and merged into `main` once it passes its playtest.

**Why it matters:** `main` always holds a playable game. A half-finished step never blocks or breaks it.

### The owner runs every git command
**Chose.**

AI tools prepare the changes and suggest the commands. The owner commits and pushes.

**Why it matters:** nothing reaches GitHub without the owner seeing it first.
