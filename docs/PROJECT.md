# Cat Cafe: Project Plan

Working title. The final name is not decided.

This file is the source of truth for what the game is, what the MVP includes, and what waits until later. Read it before planning or writing code.

**How to read it**
- **Decided** means the project owner chose it. Do not change it without asking.
- **Proposed** means it is a suggested default. Use it, but flag it when you build that part so the owner can adjust it.
- Every number in this file is Proposed unless it says otherwise. Tune numbers through playtesting.

---

## 1. Overview

A cozy Roblox game where you rescue cats, dress them up, and run a cat cafe. Customers apply to adopt your cats, and you decide when to let them go. Each day, players submit a photo of a dressed-up cat and vote for the cutest.

**One-line pitch:** Rescue cats, dress them up, and find them homes from your own cat cafe.

**The feeling to aim for:** warm, low pressure, a little silly. Saying goodbye to a cat should feel sweet, not like a punishment.

**Audience:** Roblox players who like dress-up, pets, decorating, and tycoon games. It should be easy to pick up in a short session on a phone.

**Goal:** a game that real people beyond friends enjoy. It is a fun project first.

### Design pillars
1. **Cats are characters.** Each has a name, a personality, and opinions.
2. **Cozy, never punishing.** No hunger, sickness, or decay. Ignoring a preference never costs anything.
3. **Your style.** The player can follow a cat's taste or ignore it completely.
4. **Fair.** Rare cats are never sold for Robux.

---

## 2. Core loop

1. Rescue a stray cat.
2. Dress it up and place furniture it likes.
3. The cafe earns coins by itself, even while you are offline.
4. Spend coins on menu items, outfits, and furniture.
5. Customers apply to adopt your cats. Accept for a coin reward, or keep the cat.
6. Adopted cats move to your album, which frees up time and space for the next rescue.
7. Once a day, enter the cutest cat vote and vote on other entries.

**Short session (about 5 minutes):** collect offline coins, check applications, dress one cat, vote.
**Long session (20 minutes or more):** rescue cats, decorate, visit friends, progress a story regular.

---

## 3. Current status

Last checked against the code: 2026-12-22.

| Step | Status |
|---|---|
| 1. Cafe, three cats, saved data | Built. Playtested in Studio with temporary data. Real saving is still untested, because data stores do not work in an unpublished place. |
| 1b. Spawn race fix | Done. `Players.CharacterAutoLoads` is off and `player:LoadCharacter()` runs only after the save loads and the cafe is built. Respawn is handled by hand and was verified over three deaths. |
| 1c. Personality movement | Done. Each personality has its own speed, rest length, and choice of destination in `CatConfig.Personalities`. Measured over 70 seconds: Shy started 5 walks and rested 14.9 studs out of a possible 15 from the centre, Chaotic started 33 walks, and Clingy sat 7.7 studs from its owner against 21.7 and 18.6 for the other two. Lazy and Curious are written but no cat uses them yet. |
| 2. Cat dress-up and mode toggle | Built. Four items worn in any combination, both modes, click-to-open menu, three mood states, preferences revealed as they are tried, and server-side validation on every request. One "Done when" box in 4.3 is still open because it needs real saving. |
| 2b. Petting | Changed. The `ProximityPrompt` was removed because it covered the cat and blocked clicks. Petting is now a button in the dress-up menu with a hop-and-hearts animation. Owner-only for now; see "Deferred" below. |
| 1d. Shared ground | Done. One round grass part, 344 studs across, is built once at server start under all 6 cafe slots with a 40-stud margin, so players can walk between cafes. Its top is at y 0.95, just under the cafe floors, so they do not flicker. Its size comes from `CAFE_RING_RADIUS`, `CAFE_SIZE` and the margin. Since 4a the 6 cafes stand in a ring 92 studs from `MAP_CENTER`, open fronts facing the rescue park in the middle (Proposed). Proposed: not in the original plan, and the colour is a placeholder. Checked in a solo test by standing at three spots between and in front of cafes. |
| 3a. Menu, coins, customers, offline | Done, merged into `main` on 2026-12-22. Five menu items bought from a Shop panel, passive income every second (base rate plus 5% per happy cat, capped at 25%), customers drawn by each client that walk to the register and sometimes sit, a "$ +N" pop on each sale, a coin counter, and a "While you were away" card. Petting no longer pays a coin. Tested in Studio: 17 unit tests for the money rules; income over 32 s; buying, re-buying, unknown items and the rate limit; offline pay and the 8-hour cap using `STUDIO_FAKE_AWAY_SECONDS`; leaving pays the leftover part-coin once; visit timing with 1 and 5 items; a customer's full walk, seat and exit; the shop and card clicked with the mouse; the layout on an iPhone 7 screen; a respawn; two players in a Server & Clients test, each seeing the other's customers and "$" pops (passed, run by the owner on 2026-12-22). Not tested: real saving and a real rejoin (needs publishing), the 3-customer cap actually being reached, the late-arrival and draw-distance branches of the customer script, and a player leaving while a customer is mid-walk. |
| 3b. Furniture | Done, merged into `main` on 2026-12-22. A Cat Bed (150), Sofa (300) and Cat Tree (500) bought from the shop's Furniture tab and placed in three numbered spots at the front of the cafe, with buttons to move or remove them. Cats walk to placed furniture and rest there twice as long, choosing their favourite most often; Curious cats visit more. +2% income per cat whose favourite is placed, up to +10%. Spot ids are saved as strings (`Spot1`–`Spot3`) so a save with gaps still saves. Tested in Studio: 29 unit tests (12 new); buying, placing, moving, removing, and the bonus (2.08 with Bed and Sofa, 2.12 with all three); bad and spammed requests; cats over 162 s (Mochi chose her Bed 3 times and the Sofa 0, Biscuit his Sofa 7 times and the Bed 4); a cat dropping to the floor 0.07 s after its furniture was removed; no furniture means no change; real mouse clicks through the Furniture tab; an iPhone 7 screen; a respawn. Not tested: real saving (needs publishing), two players seeing each other's furniture, and a visitor's request in play (checked by reading: it can only change the sender's own cafe). |
| 4a. Rescue | Done, merged into main. A stray appears every 10 minutes of play (the first after 2) in one of three rescue areas in a park in the middle of the ring of cafes: a parking lot, a dumpster, and a mini forest. Every 3 to 5 seconds, while the player is within 60 studs, the stray acts out its hint: a Chaotic one chases a leaf in a circle, a Shy one crouches and watches you, a Clingy one rubs its cheek side to side, a Lazy one flops over and sniffs, and a Curious one looks at you and then around. Only the drawing moves; the server's spot never changes. A corner banner says where; Rare and Legendary strays are "very special". Each player sees only their own stray. In an area a Sneak button (or C, or L3 on a gamepad) slows the player to walk speed 6. Staying close and calm fills a heart meter; running at the stray costs a heart and sends it to another spot. Treats (25 coins, from a new Treats tab in the shop; shop buttons now read "Buy for $N" or "Need $N") add a heart and calm the stray for a minute. A full meter opens a naming card: "It's a girl!" or "It's a boy!", a little photo of the cat on a pink cushion (gold frame for Legendary), its rarity, coat, personality and where it was found, and a warm line about it liking or trusting you (never about the player being chosen). The player picks a name from "Choose from 200 cat names" with a "Search for a name…" box. The cat then joins the cafe. Rarity is rolled when the stray appears: Common, Uncommon, Rare, or Legendary, needing 5, 5, 7, or 10 hearts. A full cafe (8 cats) keeps the stray waiting. Tested in Studio: 47 unit tests (16 new, one checking the ring of cafes); the whole rescue clicked through with the mouse (buy treats, sneak, treat, "Too soon", the naming window, search, join); hearts from standing close; a spook and the stray moving; teleports and repeat runs not counting; bad and spammed requests; a full cafe; a simulated rejoin keeping the stray and its hearts; a respawn mid-rescue; each of the five acts; customers and cats inside a turned cafe; the naming card on desktop and an iPhone 7 screen (search, pick, join); and the shop buttons' fit. Not tested: real saving and a real rejoin (needs publishing), two players in the same area (owner to run), a real touchscreen or gamepad, and the meow (no sound chosen yet). The mini games (4b) and adoptions (4c) come next. |
| 4b. Mini games | Done on branch `step-4b-minigames` (final review passed), to be merged into main. A Play button near the stray opens a picker with four games, all built. Slow blink: the camera moves in close to the stray, a small strip at the bottom holds the instructions, and over three rounds you hold to close your eyes and let go when the cat blinks back (all three caught is good, one or two okay). Feather wand is built too: a pink feather on a string drifts side to side over a circle on the ground in front of the stray, the circle glows gold while the feather is over it, and you press Pounce; three catches is good, one or two okay, and the 8-second clock starts at the first pounce, shown in a round clock above the strip whose ring drains as time runs out (Slow blink is untimed and has no clock). During a game, anything between the camera and the play area (a dumpster, a car, a tree, another player) is hidden on that player's screen only, and comes back when the game ends. Treat toss is built too: a heart slides along a bar in the strip (green middle, yellow either side), you tap Toss! to throw a pretend treat, green lands at the cat's paws and yellow a little to the side (both eaten), over three untimed tosses scored like Slow blink. Chin scratches is built too: press Start, then three soft pink spots on the cat's face (both cheeks and the chin) light up one at a time in a random order, each for 1.1 s; tap the lit one and the cat leans in, squints and purrs, and a missed spot just fades; scored like Slow blink, with no clock. Good +2 hearts, okay +1, the favourite game +½ with sparkles and "They loved that!"; a miss costs nothing; 10 s wait between games. The player stands still while the picker or a game is open, so walking can't scare the stray mid-game. The server hands out one-use tokens and decides the hearts. Tested in Studio: 65 unit tests; each game played through the Play button (good, okay and miss results, the favourite bonus, Close mid-game sending nothing); props hidden and restored in the forest and the parking lot; holding W or toggling Sneak mid-game moves the player 0 studs; each game's strip on an iPhone 7 screen. Not tested: a real touchscreen, the close-up camera on the phone simulator, one whole rescue through two games to naming in a single run (owner to run), and how hard the timings feel to players. |
| 4c and later | Not started |

### Files

| File in repo | Script type | Location in Studio |
|---|---|---|
| `src/shared/CatConfig.luau` | ModuleScript | ReplicatedStorage |
| `src/server/PlayerData.luau` | ModuleScript | ServerScriptService |
| `src/server/CafeServer.server.luau` | Script | ServerScriptService |
| `src/server/DressUp.luau` | ModuleScript | ServerScriptService |
| `src/client/DressUpClient.client.luau` | LocalScript | StarterPlayer.StarterPlayerScripts |
| `src/shared/MenuConfig.luau` | ModuleScript | ReplicatedStorage |
| `src/server/EconomyRules.luau` | ModuleScript | ServerScriptService |
| `src/server/EconomyService.luau` | ModuleScript | ServerScriptService |
| `src/client/CustomerClient.client.luau` | LocalScript | StarterPlayer.StarterPlayerScripts |
| `src/client/ShopClient.client.luau` | LocalScript | StarterPlayer.StarterPlayerScripts |
| `tests/RunUnitTest.luau` | ModuleScript | ServerStorage.UnitTest (named `RunUnitTest`) |
| `tests/cases/EconomyRules_Test.luau` | ModuleScript | ServerStorage.UnitTest.Cases |
| `src/shared/FurnitureConfig.luau` | ModuleScript | ReplicatedStorage |
| `src/server/FurnitureRules.luau` | ModuleScript | ServerScriptService |
| `src/server/FurnitureService.luau` | ModuleScript | ServerScriptService |
| `tests/cases/FurnitureRules_Test.luau` | ModuleScript | ServerStorage.UnitTest.Cases |
| `src/shared/RescueConfig.luau` | ModuleScript | ReplicatedStorage |
| `src/shared/CatNames.luau` | ModuleScript | ReplicatedStorage |
| `src/shared/CatModel.luau` | ModuleScript | ReplicatedStorage |
| `src/server/RescueRules.luau` | ModuleScript | ServerScriptService |
| `src/server/RescueService.luau` | ModuleScript | ServerScriptService |
| `src/server/RescueAreas.luau` | ModuleScript | ServerScriptService |
| `src/client/RescueClient.client.luau` | LocalScript | StarterPlayer.StarterPlayerScripts |
| `src/shared/MiniGameRules.luau` | ModuleScript | ReplicatedStorage |
| `src/client/MiniGames.luau` | ModuleScript | StarterPlayer.StarterPlayerScripts |
| `tests/cases/MiniGameRules_Test.luau` | ModuleScript | ServerStorage.UnitTest.Cases |
| `src/server/CatRules.luau` | ModuleScript | ServerScriptService |
| `tests/cases/CatRules_Test.luau` | ModuleScript | ServerStorage.UnitTest.Cases |
| `tests/cases/RescueRules_Test.luau` | ModuleScript | ServerStorage.UnitTest.Cases |

`ServerScriptService.UnitTestRunner` is a Studio-only Script that runs the unit tests on Play. It has no repo file; keep it Disabled except when running tests.

New scripts go in the folder that matches where they live in Studio: `src/server/` for ServerScriptService, `src/client/` for StarterPlayerScripts, and `src/shared/` for ReplicatedStorage. Add each one to this table.

`docs/PROJECT.md` and `CLAUDE.md` are documentation and have no counterpart in Studio.

The place file is `catcafe.rbxl`. The cafe is built by script when a player joins, so it does not appear in Edit mode. `ReplicatedStorage.Remotes` is also created at run time by `CafeServer`, so it is not in Edit mode either.

### Gaps against the plan

Found by comparing the code to sections 4 and 6 on 2026-12-22. None of these are bugs in what was built; they are places where the code and this file disagree.

- **`locked` is saved but unused.** It belongs to adoptions (4c). `rarity` is set on rescued cats since 4a. `likesFurniture` is read since step 3b. `personality` is now read by the movement code.
- **One sulk detail differs, deliberately.** 4.3 says a cat returns to Content after being Grumpy. The code returns it to whatever is correct at that moment, so a cat still wearing its liked item goes back to Happy rather than Content. Change 4.3 or the code if Content was meant literally.
- **Naming differs from 6.2.** The plan expects `OutfitConfig` and `OutfitService`. Outfit items live in `CatConfig` and the service is `DressUp`. Cat movement and mood sit in `CafeServer` and `DressUp` rather than a `CatService`.
- **Remote names differ from 6.4.** The plan lists `SetOutfit` and `SetDressMode`. The code uses `RequestWear` and `RequestSetMode`, plus `OpenDressUp`, `DressUpResult`, `RequestPet`, `PetResult`, and `GetDressState`. `RequestWear` takes an item name, not a slot and item ID. Step 3a adds `BuyItem` (as planned), plus `ShopResult`, `EconomyUpdate`, `CustomerVisit`, `CustomerSale`, and the `GetEconomyState` RemoteFunction. Step 3b adds `PlaceFurniture` (as planned). Step 4a replaces the planned `FeedStray` with `StrayAction`, `StrayUpdate`, and the `GetStray` RemoteFunction. Step 4b adds the `StartMiniGame` RemoteFunction and `EndMiniGame` (see 6.4).
- **No closet.** 4.3 says a thrown-off item returns to the player's closet. There is no inventory yet; the four items are always available, which matches "the four starter items are free".

### Deferred

- **Visitor petting.** 4.1 says visitors can look around and pet cats. Petting is owner-only today, because the Pet button lives in the owner's dress-up menu. The owner decided on 2026-12-22 to handle this later as part of the visitor experience, alongside the Visit menu in 4.1, rather than patching it now.

- **Free furniture placement.** Placing furniture anywhere, with moving and rotating, stays out of scope (section 5). The owner decided on 2026-12-22 to keep the three numbered spots from step 3b for now and build free placement as its own step later.

### Not yet tested

- Outfits, discovered preferences, and mode surviving a rejoin, and anything else that needs real saving. The nested upgrade in `PlayerData` that backfills `outfit` and `discovered` on older saves has also never run against a real save.
- A player leaving and freeing their slot. Close one client during a Server & Clients test, add a new player, and check that they get the freed slot.
- A full server of 6 players. Two players were tested on 2026-12-22.
- Menus on a phone screen.
- Two players rescuing in the same area at once. Each should see only their own stray, and one player running at the other's stray should change nothing. Run it in a Server & Clients test.
- The personality numbers in `CatConfig.Personalities` are Proposed and have not been tuned by eye. They were measured, not judged. Watch them in a playtest and adjust.

### Known issues
- **No session lock.** Two servers could load the same player at once and overwrite each other. Fix this before public release.
- **Dev tools to remove or disable before release.** `CatConfig.STUDIO_FAKE_AWAY_SECONDS` (must stay `nil`), `CatConfig.STUDIO_START_COINS` (10,000 test coins in Studio; set to `nil`), `RescueConfig.STUDIO_STRAY_SECONDS` (strays every 30 s in Studio; set to `nil`), the `ServerStorage.EconomyDebug` and `ServerStorage.RescueDebug` hooks (Studio only, but still code), the `ServerStorage.UnitTest` harness, and `ServerScriptService.UnitTestRunner`.
- **Phone layout of the dress-up buttons.** On an iPhone 7 screen the Roblox jump button covers part of the Mode button, and the dress-up menu (282 px tall) runs off the top of the screen. Found during 3a; not fixed, since it is the step 2 menu.
- **Cats glide through furniture.** A cat walks in a straight line, so it can pass through a piece on its way up to or down from another one. Placeholder movement; fine until real animation.
- **Only one owned furniture row fits on a small phone at a time.** The list scrolls. Fine for three pieces; revisit if more are added.
- **Customer figures stay after their owner leaves.** A customer already walking finishes its walk on other players' screens; no sale is paid. Harmless, cosmetic.
- **No meow yet.** `RescueConfig.MEOW_ASSET` is empty, so a stray appears silently with only the banner. Pick a meow sound and put its asset id there.
- **Stray hearts hide behind props.** The heart meter is drawn in the world, so a tree or car between the player and the stray hides it. Showing it on top of everything did not draw in Studio.
- **A full cafe has no way out yet.** The stray waits, but the only way to make room is adoption (4c).
- **Placeholder art.** Cats are made of block parts.
- **The cafe has three walls.** Floor, back, left, and right. There is no front wall, so the room is open on one side, which is also how players walk out to the shared ground.
- **The shared ground has no edge walls.** Walking off it kills the player, who respawns in their own cafe.

---

## 4. MVP features

The MVP is steps 1 to 7 in the build order. Each feature has a "Done when" list. A feature is not finished until every item passes in a playtest.

### 4.1 Player cafe

**Decided**
- Each player has their own cafe.
- Friends can visit it.

**Proposed**
- 6 cafes per server. Server size must match `CatConfig.MAX_CAFES`.
- One room, 40 by 40 studs.
- Visitors can look around and pet cats. Only the owner can change anything or earn coins.
- A simple "Visit" menu teleports you to any cafe in the server.

**Done when**
- [x] Every player in a full server gets a separate cafe. *(passed with 2 players on 2026-12-22; a full server of 6 is untested)*
- [x] The player always spawns in their own finished cafe.
- [ ] Leaving frees the slot for the next player. *(code is there, not tested yet)*
- [x] A visitor cannot change the owner's cafe, even with a modified client. *(passed with 2 players on 2026-12-22: clicking another player's cat does nothing. The modified-client part is checked by reading the code: every request is looked up in the asker's own save, so another player's cats cannot be reached.)*

### 4.2 Cats

**Decided**
- Cats have personalities, outfit preferences, and furniture preferences.
- Mood is the only cat need, and it only applies in Cat's Choice mode.
- There are no cat friendships or rivalries.
- Rare cats exist.

**Starter cats**

| Name | Coat | Personality | Likes to wear | Dislikes | Favorite furniture |
|---|---|---|---|---|---|
| Mochi | Cream | Shy | Bow | Hat | Bed |
| Pumpkin | Orange | Chaotic | Cape | Glasses | CatTree |
| Biscuit | Gray | Clingy | Hat | Cape | Sofa |

The likes in this table are only the defaults in the code. Since step 4b, a new player's three starter cats each get their own rolled likes, dislikes and favourite furniture, so they differ from player to player. Rescued strays roll theirs too. Likes never depend on coat, rarity or personality. Saves that already exist keep the likes they have.

**Proposed: how personality shows**

| Personality | Behavior |
|---|---|
| Shy | Keeps to the edges and moves slowly |
| Chaotic | Moves fast, changes direction, short pauses |
| Clingy | Often walks toward the owner |
| Lazy | Long rests, short walks |
| Curious | Visits customers and furniture often |

**Proposed: rarity**

| Rarity | Rescue chance | Hearts to befriend | Coats |
|---|---|---|---|
| Common | 70% | 5 | Orange, Gray, Cream, Black, White, Brown |
| Uncommon | 20% | 5 | Tabby, Tuxedo, Calico, Siamese (patterned) |
| Rare | 8% | 7 | Lilac, Blue Smoke, Cinnamon |
| Legendary | 2% | 10 | Starlight, Rose Gold (with a sparkle) |

The four tiers, their chances, and the hearts were approved by the owner on 2026-12-23. Coins paid on adoption (200, 400, 800, 1,600) belong to 4c.

Rarity is about looks. It should not make a cat earn much more than others.

**Done when**
- [x] Each cat loads with the same name, coat, personality, and likes every time.
- [x] Personality visibly changes how a cat moves.
- [x] Cats stay inside the cafe and never sink into the floor. *(cats roam to 15 studs inside a 20-stud half-width, and stay at y 1.60)*

### 4.3 Cat dress-up

**Decided**
- A toggle switches between two modes.
- **Cat's Choice:** outfits affect mood. Cats throw off only what they dislike.
- **Free Style:** cats wear anything. Mood is off and nothing is thrown off.
- A happy cat pays bonus coins.
- **A cat can wear several items at once.** There are no slots. Each of the four items toggles on and off on its own. Chosen 2026-12-22, replacing an earlier proposal of one item per slot across Head, Face, Neck, and Back.

**Proposed**
- Four items to start: Hat, Glasses, Bow, Cape.
- The four starter items are free. Later items cost coins.
- The toggle applies to the whole cafe, using the saved `dressMode` value.
- Preferences start hidden and are revealed when you try an item.

| Item reaction in Cat's Choice | Mood | Result |
|---|---|---|
| Liked | Happy | Heart effect and bonus coins |
| Neutral | Content | Cat keeps it on |
| Disliked | Grumpy for a few seconds | Cat throws it off, then returns to Content |

A disliked item is never lost. It goes back to the player's closet.

**Switching modes**
- Free Style to Cat's Choice: cats throw off any disliked item they are wearing.
- Cat's Choice to Free Style: outfits stay on and mood is hidden.

**Done when**
- [x] The owner can open a menu by clicking their cat.
- [x] Items attach correctly and follow the cat while it moves.
- [x] Both modes behave as described above. *(except the bonus coins, which wait for step 3)*
- [ ] Outfits and mode are still there after rejoining. *(cannot be tested until the place is published)*
- [x] A player cannot dress another player's cat. *(passed with 2 players on 2026-12-22; every request is checked against the asker's own save)*

### 4.4 Menu and coins

**Decided**
- Players buy menu items. The items are made and served automatically.
- The cafe earns while the player is offline.
- Hands-on cooking is not in the MVP.

**Proposed starter menu**

| Item | Cost | Coins per minute |
|---|---|---|
| Drip Coffee | Free starter | 2 |
| Cat Cookie | 100 | 3 |
| Strawberry Milk | 300 | 6 |
| Paw Print Latte | 800 | 12 |
| Fish Cake | 2,000 | 25 |

**Proposed earning rules**
- Online income per minute is the sum of all owned menu items.
- Each happy cat adds 5%, up to 25% total.
- Each cat whose favorite furniture is placed adds 2%, up to 10% total.
- Offline income is 50% of the base rate, with no bonuses, capped at 8 hours.
- Show one "While you were away" popup with the total.
- Customers walking in and sitting down are visual only. Income does not depend on them.

**Done when**
- [x] Buying an item removes the right number of coins and raises income.
- [x] A purchase fails safely if the player cannot afford it or already owns it.
- [ ] Offline coins are paid once per return, never twice. (Written: `lastSeen` is reset on join. Needs a real rejoin with saving to check.)
- [x] The offline cap works after a long absence. (Checked with a faked 100,000-second absence: paid for 8 hours.)

### 4.5 Furniture

**Decided**
- Cats have furniture preferences.
- There is no penalty for ignoring them.

**Proposed**
- Three pieces to start: Bed, CatTree, Sofa.
- Fixed placement spots for the MVP. Free placement is a stretch goal.
- Cats sometimes walk to furniture and rest there. They choose their favorite more often.
- The furniture bonus works in both dress modes.

**Done when**
- [ ] Furniture can be bought, placed, and removed, and it saves. (Bought, placed, and removed: checked. Saving needs publishing.)
- [x] Cats use furniture and visibly prefer their favorite.
- [x] A cafe with no furniture loses nothing.

### 4.6 Rescues

**Decided**
- Players rescue strays.
- Rare cats come only from rescuing. They are never sold for Robux.

**Decided by the owner on 2026-12-23** (design: `docs/superpowers/specs/2026-12-23-rescues-design.md`)
- Strays are found in rescue areas: a parking lot, a dumpster, and a mini forest. More areas come later.
- A stray appears about every 10 minutes of play, announced by a meow and a banner in the corner.
- A Sneak button appears in rescue areas. Walking slowly earns trust; running at a stray scares it.
- A heart meter shows how much the stray likes the player. Treats bought with coins make strays less skittish.
- Mini games raise the meter (built in 4b: Slow blink, Feather wand, Treat toss, Chin scratches). The player chooses from all four; good earns 2 hearts, okay earns 1, and the stray's favourite game earns half a heart more. Difficulty is very easy.
- A stray's favourite game is learned from a hint about how it behaves.
- Each player sees only their own stray.
- Rarity, gender, and traits are rolled by the server when the stray appears. Rare and Legendary strays need more hearts (7 and 10).
- Before it is named the stray is called "they"; after, he or she. Genders are "boy" and "girl".
- The player names the cat from a long list with a search box. Free typing is a stretch goal because it needs text filtering.
- Room for 8 cats.
- Strays wait patiently. A stray never leaves because the player was slow, and a full cafe keeps it waiting.

**Proposed numbers** (in `RescueConfig`): first stray after 2 minutes; within 12 studs counts as close; sneak speed 6; moving faster than 9 towards the stray spooks it; teleport-sized jumps (over 30 studs/s) are ignored; half a heart per 10 calm seconds; a spook costs 1 heart and gives 5 safe seconds; a treat costs 25, adds 1 heart, calms for 60 seconds, and has a 15-second cooldown; at most 99 treats.

**Done when**
- [x] A stray appears, can be befriended, and joins the cafe. *(4a, without mini games)*
- [x] The new cat has a valid personality, likes, rarity, and gender.
- [x] A full cafe shows a clear message and does not lose the stray.
- [x] Mini games raise the meter. *(4b)*

### 4.7 Adoptions and album

**Decided**
- Customers submit applications. The player accepts or denies each one.
- Every applicant is a good home. There are no trick or bad applications.
- An adopted cat leaves the cafe and stays in the player's cat album.
- Accepting pays coins.
- Players can lock as many cats as they want. Locked cats never get applications.

**Proposed**
- A new application arrives about every 15 minutes while playing, with up to 3 waiting.
- An application shows the applicant's name, home, reason, and which cat they want.
- Applications are built from templates that match the cat's personality.
- Denying has no penalty. The reply is always kind.
- Reward: 200 coins for Common, 400 for Uncommon, 800 for Rare.
- Accepting asks "Are you sure?" because it is permanent.
- The album stores the cat's name, look, final outfit, new home, and adoption date.
- One letter arrives the next time the player joins after a day has passed.

**Example application**

> **Name:** Theo
> **Wants to adopt:** Mochi
> **Home:** A quiet apartment with a big sunny window
> **Why:** "I read a lot, and Mochi sat by my feet for an hour without making a sound. I think we'd get along."

**Example letter**

> "Mochi picked the window seat on day one. She still hides when the doorbell rings, but she comes out faster now."

**Done when**
- [ ] Applications only target unlocked cats that are still in the cafe.
- [ ] Locking a cat removes its waiting applications.
- [ ] Accepting moves the cat to the album and pays exactly once.
- [ ] Denying removes only that application.
- [ ] If all cats are locked, the game explains why no applications arrive.

### 4.8 Player character

**Decided**
- Players use their own Roblox avatar plus cafe outfits.

**Proposed**
- Three cafe outfits to start: classic apron, pastel barista, cat hoodie.
- Outfits can be turned off to show the normal avatar.
- Wearing a set that matches a cat is visual only.

**Done when**
- [ ] A cafe outfit can be put on and taken off without breaking the avatar.
- [ ] The choice saves and survives respawning.

### 4.9 Daily cutest cat vote

**Decided**
- Players vote on the cutest cat outfit.
- Each entry shows the cat on a cat cafe background.
- Votes are always anonymous to players.

**Proposed**
- One entry per player per day. The day resets at 00:00 UTC.
- Pick a cat, a pose, and one of three backgrounds.
- Save the entry as data (coat, outfit, pose, background). Do not save an image. Each client draws it with a ViewportFrame.
- Voters see two entries at a time and pick the cuter one. This gives late entries a fair chance.
- Players cannot vote on their own entry.
- The server stores who voted only to block repeat votes. It never sends that to any client.
- Voting pays a small reward, up to 10 votes per day.
- Results show the top 10 the next day. Entrants see their own result privately.
- Rewards are coins and a cosmetic ribbon. Everyone who enters gets something.

**Done when**
- [ ] Entries appear across different servers.
- [ ] Entry and vote limits hold after rejoining or changing servers.
- [ ] No client can find out who voted for what.
- [ ] The day changes cleanly while players are online.

### 4.10 Story regular

**Proposed.** The owner asked how story could work and has not approved a script yet. Get approval on the writing before building it.

One regular customer with four short scenes, unlocked by days played or cafe progress.

**Mina, a tired nursing student**
1. She orders the same coffee every visit.
2. She keeps sitting near one of your cats.
3. She admits her apartment feels lonely.
4. She applies to adopt that cat. If accepted, she sends letters. If denied, she keeps visiting and can apply again later.

If the cat she likes is locked or already adopted, she grows close to a different one. If every cat is locked, she stays a regular and does not apply.

**Done when**
- [ ] Scenes play in order, once each, and progress saves.
- [ ] Accepting and denying both lead to a kind outcome.

---

## 5. Out of scope for the MVP

- Trading cats or items
- Hands-on cooking and serving
- Player-made clothing patterns
- Free furniture placement
- Any Robux purchase
- Player-typed text, including custom names and captions
- Staff, multiple rooms, or multiple cafe locations
- Cat friendships, rivalries, breeding, hunger, or sickness

If a task seems to need one of these, stop and ask.

---

## 6. Technical design

### 6.1 Rules
1. **The server decides everything.** Clients send requests like "put item X on cat Y." They never send coins, prices, rarity, or results.
2. **Validate every request.** Check types, ownership, price, limits, and how often the player is calling.
3. **Never overwrite a real save with blank data.** If loading fails in a live server, kick the player with a friendly message.
4. **Keep content in config.** Adding an outfit or menu item should not need changes to game logic.
5. **Use `task.wait`, `task.spawn`, and `task.delay`.** Do not use the older global versions.
6. **Clean up.** Disconnect events and destroy instances when a player leaves.

### 6.2 Proposed structure

```
ReplicatedStorage
  CatConfig            shared settings, coats, starter save
  OutfitConfig         outfit items, slots, prices
  MenuConfig           menu items, prices, income
  FurnitureConfig      furniture and prices
  Remotes              RemoteEvents and RemoteFunctions
ServerScriptService
  PlayerData           load, save, session lock
  CafeServer           cafe slots, spawning, cleanup
  CatService           cat models, movement, mood
  OutfitService        dress-up requests
  EconomyService       income, purchases, offline earnings
  RescueService        strays and rarity rolls
  AdoptionService      applications, album, letters
  VoteService          daily entries and votes
StarterPlayerScripts
  UI controllers       one per menu
```

Split a file out when its feature is built, not before.

### 6.3 Save data

Fields that exist now:

```lua
{
	version = 1,
	coins = 50,
	dressMode = "CatsChoice", -- or "FreeStyle"
	nextCatId = 4,
	lastSeen = os.time(), -- set at every save and on join; a new save starts at now, so it earns nothing offline
	ownedMenu = { DripCoffee = true }, -- [itemId] = true; added in step 3a
	ownedFurniture = {}, -- [itemId] = true; added in step 3b
	album = {},
	furniture = {}, -- [spotId] = itemId, e.g. { Spot1 = "Bed" }; spot ids are strings so gaps still save
	catSlots = 8, -- added in step 4a
	treats = 0, -- added in step 4a
	nextStrayAt = 120, -- seconds of play until the next stray; added in step 4a
	stray = nil, -- the waiting stray, or nil; added in step 4a:
	-- { area = "Forest", spot = 3, rarity = "Rare", gender = "Girl", coat = "Lilac",
	--   personality = "Shy", likesOutfit = "Bow", dislikesOutfit = "Hat",
	--   likesFurniture = "Bed", hearts = 2.5 }
	cats = {
		{
			id = 1, name = "Mochi", coat = "Cream", personality = "Shy",
			rarity = "Common", gender = "Girl", locked = false, outfit = {}, -- gender added in 4a
			discovered = {}, -- [itemName] = true once the player has tried it
			likesOutfit = "Bow", dislikesOutfit = "Hat", likesFurniture = "Bed",
		},
	},
}
```

`outfit` holds `[itemName] = true` for everything the cat is wearing. `discovered`
records which items the player has tried on that cat, which is what reveals a
like or a dislike in the menu. Both are nested inside `cats`, so `PlayerData`
backfills them per cat on load rather than relying on the top-level fill.

Proposed additions, added when their feature is built:

```lua
{
	ownedOutfits = {},  -- [itemId] = true
	cafeOutfit = nil,   -- the player's own cafe outfit
	applications = {},  -- waiting applications
	letters = {},       -- letters from adopted cats
	story = {},         -- [regularId] = last scene seen
	daily = { day = 0, entered = false, votes = 0 },
}
```

**Data rules**
- Save only simple values: numbers, strings, booleans, and tables of those. No `Color3`, `Vector3`, or Instances.
- Save IDs, not prices or colors. Look those up in config.
- `PlayerData` fills in missing top-level fields from `CatConfig.newSave()`. Nested fields need their own upgrade step.
- Raise `version` and write a migration when a field changes meaning.
- Never reuse a cat ID.

### 6.4 Remotes (Proposed)

| Name | Client sends | Server checks |
|---|---|---|
| SetOutfit | cat ID, slot, item ID or nil | Owns cat, owns item, item fits slot |
| SetDressMode | mode name | Mode is valid |
| BuyItem | category, item ID | Built in 3a. Category is "Menu", (since 3b) "Furniture", or (since 4a) "Treat" with item "Treat", item exists, not owned, enough coins, at most 5 requests per 2 seconds. Answered by `ShopResult`. |
| PlaceFurniture | spot ID, item ID or nil | Built in 3b. Spot is `Spot1`–`Spot3`, item exists and is owned; nil empties the spot; a placed piece moves. Shares BuyItem's rate limit. Answered by `ShopResult`. |
| SetCatLocked | cat ID, true or false | Owns cat |
| AnswerApplication | application ID, accept or deny | Application exists, cat is present and unlocked |
| StrayAction | "treat", or "name" and a name | Built in 4a, replacing the planned FeedStray. "treat": a stray exists, not full, the player holds a treat and is within 12 studs, 15 s since the last. "name": the stray's meter is full, the cafe has room, and the name is on the list. Unknown actions are ignored. Shares BuyItem's rate limit. Answered with a "result" on StrayUpdate. |
| GetStray | nothing (RemoteFunction) | Built in 4a. Returns the player's own stray, or nil. |
| StrayUpdate | (server to one client) | Built in 4a. "appear", "hearts", "move", "hint", "calm", "ready", "gone", and "result"; since 4b also "game" (the result, hearts gained, whether it was the favourite, and the wait, or why it was refused). Sent only to the stray's owner. |
| StartMiniGame | game id (RemoteFunction) | Built in 4b. A stray exists and isn't full, the game is one of the four, the player is within 12 studs, and the 10 s wait since the last game is over. Returns a one-use token, or a reason and the seconds left to wait. Shares BuyItem's rate limit. |
| EndMiniGame | token, "good", "okay" or "miss" | Built in 4b. The token is the open game's, at least the game's minimum time has passed, and the player is within 12 studs. The server looks up the hearts (good 2, okay 1, +0.5 for the favourite, capped), then starts the 10 s wait. Closing a game sends nothing. Shares BuyItem's rate limit. Answered with a "game" update. |
| SubmitEntry | cat ID, pose, background | Not entered today, owns cat, values are valid |
| CastVote | matchup ID, choice | Server issued the matchup, under limit, not own entry |

### 6.5 Daily vote storage
- Entries and votes must work across servers, so they need a shared data store or a memory store.
- Check current Roblox documentation for size and request limits before choosing.
- Batch writes. Do not write to storage on every vote if it can be avoided.
- If storage fails, hide the vote feature and keep the rest of the game running.

### 6.6 Performance
- Test on a phone or the Studio device emulator. Many Roblox players are on mobile.
- Cat movement runs on the server today. If it looks choppy or costs too much with 6 full cafes, move the visuals to the client.
- Only draw ViewportFrames that are on screen.

---

## 7. Art, UI, and sound

- **3D:** chunky, low-poly, rounded, warm lighting.
- **2D:** pixel art menus, icons, and photo frames. Set image `ResampleMode` to Pixelated so edges stay sharp.
- **Do not plan on pixel art textures for 3D models.** Roblox tends to blur them.
- **Color theme:** not decided. The placeholder is cream walls, a wood floor, and soft pink.
- **UI:** large buttons, readable on a phone, usable with one thumb. Never rely on color alone.
- **Order of work:** make it function first, then style it.
- **Sound:** soft cafe music, purrs, meows, a coin sound, and a volume setting. Only use audio the project has the right to use.
- **Assets:** check any free model for hidden scripts before adding it.

---

## 8. Build order

1. **Foundation:** cafe, three cats, saved data, spawn fix
2. **Dress-up:** four items, both modes, mood
3. **Economy:** menu, coins, offline earnings, furniture
4. **Rescue and adopt:** strays, rarity, applications, locks, album, letters
5. **Player character:** cafe outfits
6. **Daily vote:** entries, voting, results
7. **Story regular:** Mina, after the script is approved
8. **Polish and release:** tutorial, art pass, sound, session lock, public test

Finish and playtest each step before starting the next. The game should be playable at the end of every step.

### If time runs short
Cut in this order: story regular, player cafe outfits, letters. Keep dress-up, menu, rescues, adoptions, and the daily vote. Those are the game.

---

## 9. Testing

### Every feature
- [ ] No red errors in Output
- [ ] Works after leaving and rejoining
- [ ] Works after the character respawns
- [ ] Works with two or more players (use a local server test in Studio)
- [ ] Bad requests are rejected without breaking anything
- [ ] Menus fit on a phone screen

### Before public release
- [ ] Place published and saving tested with real data
- [ ] Session lock in place
- [ ] Data survives a server shutdown
- [ ] A full server of 6 runs smoothly
- [ ] New players understand the first 2 minutes without help
- [ ] Test coins and debug tools removed
- [ ] Roblox's current publishing, content, and age requirements reviewed
- [ ] Private test with a small group, then fixes, then public

---

## 10. Success checks (Proposed)

- A new player dresses a cat within 2 minutes.
- Testers can explain the two dress modes in their own words.
- Testers come back the next day without being asked.
- At least one tester hesitates before accepting an adoption. That means they care about the cat.

---

## 11. Stretch goals

None of these are approved for building yet.

### Near term
- More outfits, themed sets, and seasonal items
- More coats, personalities, and menu items
- More story regulars
- Free furniture placement and wallpaper
- Custom cat names, using Roblox text filtering
- Daily themes for the vote, like "spooky" or "picnic"
- Guest book and gifts when visiting friends

### Bigger features
- **Hands-on cafe mode:** cook and serve orders for bonus coins. The automatic cafe stays as the default.
- **Recipe discovery:** combine ingredients to unlock menu items
- **Latte art:** draw a simple pixel design for your drinks
- **Player-made patterns:** design clothing on a pixel grid and share it. This needs moderation and reporting first.
- **Photo mode:** more poses, props, and frames
- **Cafe expansion:** extra rooms, a garden, or new locations
- **Co-op cafe:** run one cafe with a friend
- **Daily puzzle:** a short cat puzzle with a shareable result
- **Living world:** weather, seasons, and visitors that change over time

### Experimental
- **Cat personality model:** train a small model outside Roblox on play data to suggest outfits or generate cat behavior, then bring the results in as config. Only worth trying if it makes cats feel more alive.

### Money, if ever
- Cosmetic items only
- Rare cats are never sold for Robux. **This is Decided.**
- No paid random rewards
- Nothing that affects the daily vote

---

## 12. Open questions

Ask the owner before building the part that depends on each one.

1. What is the final name?
2. What is the color theme and overall look?
3. Is Mina the right first story regular, and is her script approved?
4. Should a cat's likes start hidden or be shown right away?
5. ~~Can the player adopt out their last cat?~~ Yes (owner, 2026-12-23).
6. Should the dress mode apply to the whole cafe or to each cat?
7. Should the vote show two entries at a time, or a scrolling gallery with hearts?
8. Do visitors get any reward for visiting?

---

## 13. Working rules for AI coding tools

1. Read this file and the existing code before making changes.
2. Work on one build step at a time. Show a short plan before writing code.
3. Ask before changing anything marked Decided or adding anything out of scope.
4. Keep the files in this repo matched to the scripts in Studio.
5. Playtest after each change and report what was tested and what was not.
6. Do not publish the place, change its settings, or delete existing work without asking.
7. Do not add free models, packages, or outside code without asking.
8. Prefer small, readable changes over rewrites.
9. When a step is finished, update the status table in section 3.
10. Never put keys, passwords, or personal information in this repo.
