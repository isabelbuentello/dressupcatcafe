# Step 4a and 4b: Rescues and mini games — design

Date: 2026-12-23. Status: approved by the owner on 2026-12-23, with genders added.
Source: `docs/PROJECT.md` sections 4.2 (rarity), 4.6 (rescues), 6 (technical rules), 9 (tests), and the owner's answers in the planning conversation of 2026-12-23. Step 4c (adoptions, album, letters) gets its own design after 4b is built.

## Intent

Rescuing a stray should feel like befriending a real, nervous cat. You hear a meow, go looking, creep up slowly, and win it over: with treats, patience, and little games the cat enjoys. Rarer cats are shyer and take longer, so finding a Legendary is a moment. When it trusts you, you name it and it joins your cafe.

It should feel patient and cozy. A stray never leaves because you were slow, a missed mini game costs nothing, and nobody else can scare off or take your stray.

## Goals

- About every 10 minutes of play, a stray appears in one of three rescue areas: a parking lot, a dumpster alley, and a mini forest.
- A meow and a corner banner tell you a cat is nearby and where.
- Walking into a rescue area shows a Sneak button. Sneaking up fills the cat's heart meter slowly; running at it costs a heart and it dashes a short way off.
- A personality hint appears when you get close.
- Treats bought with coins give a heart and calm the stray.
- Four mini games (4b), any of which you can pick: good +2 hearts, okay +1, the cat's favourite game +0.5 more.
- Hearts needed by rarity: Common 5, Uncommon 5, Rare 7, Legendary 10.
- At full hearts you name the cat from a long, searchable list, and it joins the cafe, up to 8 cats.
- The server decides everything that matters: when strays appear, rarity, traits, hearts, and joining.

## Non-goals (this step)

- Adoptions, locks, the album, and letters (step 4c).
- Buying more cat room (more than 8). The owner said 8 is enough for now.
- Free typing of names. The search box only searches the list; nothing typed is shown to anyone.
- More rescue areas. The build only makes adding one easy.
- A stray physically walking home behind you (see "Later").
- Real cat art. Strays use the existing block cats with new coat colours and patterns.

## Anti-goals (a failure even if it works)

- A stray leaving, or hearts being lost for good, because the player was slow, missed a game, or logged off.
- Another player seeing, scaring, or taking your stray.
- Mini games that are hard to win on a phone or with lag. They must be very easy.
- The client deciding rarity, traits, hearts, or that a cat joins (6.1).
- A full cafe losing the stray.
- A cheater getting extra rare-cat rolls. The worst a cheater may do is win mini games without playing them.

## Approaches considered

| | How | Trade-off |
|---|---|---|
| **A. Server runs the stray, client draws it (chosen)** | Server keeps each stray's place, hearts and traits, and checks distance and speed from the player's character. Only the owner's screen draws the stray. Mini games play on the client and report good, okay or miss; the server caps what it accepts. | Most code, but it matches step 3's customers. Rarity and joining cannot be faked. |
| B. Client runs the rescue | The client does everything and the server only accepts "rescued" after enough time. | Simplest, but a cheater could rescue instantly and over and over, getting free rare rolls. Rejected. |
| C. Server-made stray models hidden from others | A real model in the world. | Roblox cannot hide a shared object from some players. Not possible. |

The owner chose **A** on 2026-12-23.

## Decided by the owner in this conversation

- Three rescue areas for now (parking lot, dumpster, mini forest), with more to come later.
- Strays appear about every 10 minutes. A meow plus a corner banner or bubble.
- Sneak button that appears when you enter a rescue area. Running at a stray scares it.
- A heart meter, Pokémon style. Treats bought with coins make strays less skittish.
- All four mini games, chosen by the player. Good +2 hearts, okay +1. Very easy, to allow for phone controls and lag.
- Each personality has a favourite game worth an extra half heart (Shy and slow blink: 2.5 for a good result).
- The favourite is learnt from a behaviour hint, not shown plainly.
- Private strays: each player sees only their own.
- Rarity: Common 70% / 5 hearts / 200 coins on adoption; Uncommon 20% / 5 / 400; Rare 8% / 7 / 800; Legendary 2% / 10 / 1,600. Rolled when the stray appears.
- Names from a long suggested list, with a search box. Not free typing.
- Room for 8 cats.
- A player may adopt out their last cat (open question 5; used in 4c).
- Every cat has a gender, boy or girl, rolled by the server with rarity. In-game text calls a cat "they" until its gender is known, then "he" or "she". The album (4c) will show which coat and gender pairs you have rescued, such as an orange girl but not yet an orange boy. The words are "boy" and "girl".

## Design

### Build in two halves

- **4a: Rescue.** Areas, appearing, meow and banner, sneaking, hearts, running, hints, treats, joining, naming. Playable on its own: sneaking and treats fill the meter.
- **4b: Mini games.** The four games and their picker, plugged into the hearts from 4a.

### New files (following 6.2)

| Repo file | Studio location | Job |
|---|---|---|
| `src/shared/RescueConfig.luau` | ReplicatedStorage | Areas, rarities, coats by rarity, hints, mini game favourites, all rescue numbers |
| `src/shared/CatNames.luau` | ReplicatedStorage | The suggested name list (about 200) |
| `src/server/RescueRules.luau` | ServerScriptService | Pure rules: rolls, hearts, spooking, mini game checks, names, room. Unit tested |
| `src/server/RescueService.luau` | ServerScriptService | Per-player stray state, timers, remotes, joining |
| `src/server/RescueAreas.luau` | ServerScriptService | Builds the three areas once at startup |
| `src/client/RescueClient.client.luau` | StarterPlayerScripts | Draws the stray and meter, banner, meow, Sneak, treat button, naming |
| `src/client/MiniGames.client.luau` (4b) | StarterPlayerScripts | The game picker and the four games |
| `tests/cases/RescueRules_Test.luau` | ServerStorage.UnitTest.Cases | Unit tests |

`CafeServer` gains a way to add a cat to a live cafe (build its model and start its wander). `CatConfig` gains the new coats. `EconomyService`/`EconomyRules` gain treat buying.

### The world

The three areas are built by the server at startup, out of placeholder parts, on the shared ground behind the row of cafes (the cafes' open fronts face +Z, so behind is −Z). The ground is extended to fit them. Each area is listed in `RescueConfig.Areas` with a centre, a size, a display name ("the parking lot"), and a list of hiding spots. Adding an area means building it and adding a row.

- **Parking lot:** grey asphalt, painted lines, two block cars.
- **Dumpster alley:** a brick wall, a dumpster, crates, a bin.
- **Mini forest:** grass, block trees, bushes, a log.

Each area is a plain box region; the client and server both test "inside the area" against it.

### Save data

New top-level fields, filled in for old saves by `PlayerData`:

```lua
catSlots = 8,
treats = 0,          -- treats owned
stray = nil,         -- the current stray, or nil (see below)
nextStrayAt = 0,     -- seconds of play left until the next stray; counts down only while playing
```

`stray` holds only simple values, so a stray and its hearts survive leaving and rejoining:

```lua
stray = {
	area = "Dumpster", spot = 2,
	rarity = "Rare", gender = "Girl", coat = "Lilac", personality = "Shy",
	likesOutfit = "Bow", dislikesOutfit = "Hat", likesFurniture = "Bed",
	hearts = 3.5,          -- in half steps
}
```

Cats gain a `gender` field, `"Boy"` or `"Girl"`. The starter cats get theirs in an upgrade step for old saves, since nested fields are not filled in automatically: Mochi is a girl (as in 4.7's example letter), and Pumpkin and Biscuit are boys.

A joining cat gets `id = nextCatId` (then `nextCatId += 1`, never reused), the chosen name, and the stray's traits, with `locked = false`, `outfit = {}`, `discovered = {}`. It is saved at once, with the stray cleared.

### Appearing

- One stray per player at a time. While none exists, `nextStrayAt` counts down while the player is in the game; at 0 the server rolls a stray in a random area and spot. First stray of a new save: after 2 minutes, so new players meet one early.
- The server rolls rarity (70/20/8/2), a gender (boy or girl, even chance), a coat from that rarity's coat list, a personality (equal chance of the five), likes for outfit and furniture, and a dislike different from the like.
- The owner's client gets the stray, plays a meow, and shows the corner banner: "You hear a cat near the dumpster…", or "You hear a very special cat…" for Rare and Legendary. The banner stays until dismissed or you reach the area. A stray that was saved is re-announced on join.
- If the cafe is full (cats = `catSlots`), strays still appear, and the banner says so: "…but your cafe is full."

### Sneaking, hearts and running

The server reads the owner's character position every 0.25 s while they are inside the stray's area. The client sets walk speed; the server only measures.

- **Sneak:** a button (and a key, and a gamepad button) appears inside any rescue area and toggles walk speed to 6 (normal is 16). Leaving the area turns it off. Built with Roblox's Input Action System.
- **Close and calm:** within 12 studs and moving slower than 9 studs/s, the stray gains 0.5 hearts every 10 s.
- **Running:** within 12 studs and moving faster than 9 studs/s towards the stray, the stray loses 1 heart (never below 0) and dashes to another hiding spot in the same area. It never leaves the area. After a dash it cannot be spooked again for 5 s.
- **Hint:** the first time you come within 12 studs, the banner shows the personality hint.
- **Meter:** hearts float above the stray, in halves, out of 5, 7 or 10.

### Treats

- Bought in the shop, in a new Treats row: 25 coins each, through `BuyItem`, which gains a consumable category (adds to `treats` instead of owning).
- Near the stray (within 12 studs), a "Give treat" button uses one: +1 heart, and the stray stays **calm** for 60 s, meaning running does not spook it. One treat every 15 s.

### Mini games (4b)

A "Play" button near the stray opens a picker with all four games. You pick one, play for 5–8 seconds, and get good, okay or miss. After any game there is a 10 s wait before the next.

| Game | What you do | Good | Okay |
|---|---|---|---|
| Slow blink | Hold a button to close your eyes; let go when the cat blinks back | Release within 1 s of the blink | Within 2 s |
| Feather wand | A feather drifts around slowly; tap it while it is inside the big pounce circle, 3 times | 3 hits | 1–2 hits |
| Treat toss | A power bar slides slowly; tap to stop it in the zone (no aiming) | Wide green zone | Wider yellow zone |
| Chin scratches | Three spots on the cat's face glow one at a time; tap each while it glows | 3 of 3 | 1–2 of 3 |

All timings and zone sizes live in `RescueConfig` and are generous on purpose. Treat toss uses no real treat.

**Favourites:** Shy → slow blink, Chaotic → feather wand, Clingy → chin scratches, Lazy → treat toss, Curious → every game counts as its favourite. A good or okay result in the favourite game earns 0.5 more, and the hearts sparkle.

**Trust checks:** the client asks the server to start a game and gets a token. The server accepts one result per token, only if at least the game's minimum time has passed, the player is within 12 studs, and the 10 s wait is over. A result is only ever "good", "okay" or "miss"; the server looks up the hearts.

**Hints** (one per personality; wording is the builder's to polish). The stray's gender is not shown yet, so hints say "they":

- Shy: "They keep their distance and watch you without blinking…"
- Chaotic: "They're chasing a leaf in circles!"
- Clingy: "They rub their cheek against everything nearby."
- Lazy: "They're sprawled out, sniffing for snacks."
- Curious: "They peek at you, then at everything else."

### Joining and naming

- At full hearts the stray stops reacting and a naming window opens, which reveals the gender ("It's a girl!" or "It's a boy!"): a search box over the name list, matching from the start of names and then anywhere in them, with a few random suggestions shown before you type. Tap a name, then "Welcome home!".
- The server checks the name is in the list (names may repeat), that the stray is full, and that there is room. Then it creates the cat, saves, adds it to the live cafe with a hearts pop, and clears the stray. `nextStrayAt` restarts at 10 minutes.
- **Cafe full:** the naming window instead says "Your cafe is full. Your new friend will wait here until there's room." The stray stays at full hearts, saved. Room opens when a cat is adopted (4c); the window can be reopened at the stray.

### Rarity looks

Coats are saved by name. `CatConfig.Coats` keeps working for the starter coats; each new coat gets a base colour and, for Uncommon and up, an accent drawn on the existing parts (stripes on the body, a white chest, coloured ears and tail). Legendary cats also get a small sparkle effect. Proposed coat lists:

- Common: Orange, Gray, Cream, Black, White, Brown.
- Uncommon (patterned): Tabby, Tuxedo, Calico, Siamese.
- Rare (special colours): Lilac, Blue Smoke, Cinnamon.
- Legendary (special plus sparkle): Starlight, Rose Gold.

### Remotes

| Name | Direction | Carries |
|---|---|---|
| StrayUpdate | server → owner | stray appeared (area, rarity tier label, coat, hearts, max), moved, hearts changed, hint, calm, ready to name, gone |
| StrayAction | client → server | "treat"; "name", name; "openName" |
| StartMiniGame (RemoteFunction, 4b) | client → server | game id → token, or a reason |
| EndMiniGame (4b) | client → server | token, "good" / "okay" / "miss" |

`BuyItem` gains category "Treat". These replace the planned `FeedStray` row in 6.4. All share the existing rate limit of 5 requests per 2 s.

### Sound

The meow uses Roblox's newer audio objects (an `AudioPlayer` wired to the listener) rather than the old `Sound`. The asset is a free meow from the Creator Store, picked by the builder; if none fits, the banner works without sound.

## Proposed numbers (all tunable)

| What | Value |
|---|---|
| Time between strays | 10 min of play (first one after 2 min) |
| Close distance | 12 studs |
| Sneak speed / running threshold | 6 / 9 studs per second |
| Calm sneaking gain | 0.5 hearts per 10 s |
| Running cost | 1 heart, then 5 s safe |
| Treat | 25 coins, +1 heart, calm 60 s, one per 15 s |
| Mini game wait | 10 s |
| Mini game results | good +2, okay +1, favourite +0.5 |

## Testing

- **Unit tests (RescueRules):** rarity roll bands at exact boundaries; gender is always "Boy" or "Girl"; the starter-cat upgrade gives each starter its gender and leaves other cats alone; max hearts per rarity; heart gains, the favourite bonus, and the cap at max; never below 0; spook only when close and fast; calm blocks spooking; token accepted once, refused early, refused when far, refused during the wait; unknown results refused; names in and out of the list; room full; dislike never equals like.
- **Playtests:** a stray appears (with a shortened timer), banner and meow; sneak in and fill; run in and watch it dash; give treats; play each mini game on computer and on a phone layout; name and join; a full cafe keeps the stray; leave and rejoin keeps the hearts; a second player never sees your stray.
- Section 9's standing checks: no red errors, phone screen, bad requests rejected.

## Later, not in this step

- The stray following you home on foot.
- Buying more cat room.
- More rescue areas, and areas that suit certain coats.
- Real cat models and animations.

## Builder's calls

- The exact area positions, sizes, and props.
- After joining, any text that mentions a cat uses "he" or "she" from its gender; before that, "they".
- Coat colours and how patterns are drawn on block cats.
- Hint wording and the name list (warm, varied, cat-like names; no real people).
- The banner's look and the meter's look, matching the shop's style.
- How a Studio-only shortcut makes strays appear quickly for testing (like `STUDIO_START_COINS`).
