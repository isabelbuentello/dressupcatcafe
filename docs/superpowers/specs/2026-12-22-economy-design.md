# Step 3: Economy — design

Date: 2026-12-22. Status: waiting for owner approval.
Source: `docs/PROJECT.md` sections 4.4 (menu and coins), 4.5 (furniture), 6 (technical rules), 9 (tests).

## Intent

The cafe starts making money, and you can see it happening. Little customers walk in from the grass, buy something at the register, and "$ +12" floats up as the coins land. The coins buy menu items, which raise income, and furniture, which cats like to rest on. The cafe keeps earning at half rate while the player is away.

It should feel cozy and alive, not like a spreadsheet. Nothing punishes a player for ignoring any of it.

## Goals

- Menu items can be bought, and they raise income (4.4).
- Income is paid out through visible customer sales at the register, with a "$ +N" pop.
- Happy cats and favourite furniture add small bonuses. The happy bonus is **Decided** in 4.3.
- Offline earnings are paid once per return, capped, with a "While you were away" popup.
- Furniture can be bought, placed in fixed spots, moved, and removed, and cats visibly prefer their favourite piece (4.5).
- It stays smooth with 6 full cafes on a phone.

## Non-goals (this step)

- Hands-on cooking or serving (out of scope, section 5).
- Free furniture placement (out of scope).
- Any Robux purchase (out of scope).
- Making income depend on customers. They only decide *when* coins are paid, never *how many*.
- Moving cat movement to the client. That is a separate job, noted below.
- Showing customers that were already inside to a player who joins late.

## Anti-goals (a failure even if it works)

- Any way to lose coins or income by ignoring cats, furniture, or the game.
- The client deciding any amount: coins, price, or sale value (6.1).
- Offline coins paid twice for one absence.
- Customers that look steppy or cost the server noticeable time.

## Approaches considered

| | How | Trade-off |
|---|---|---|
| A. Server moves customers | Server builds and tweens customer models, like the cats today | Least code and reuses the cat code, but every movement step goes over the network to every player. Steppy on weak connections, and it adds to the server load the cats already create. |
| **B. Server schedules, client draws (chosen)** | Server decides each visit and sale ahead of time and pays at the scheduled moment. Each client animates the figures to match. | About 30–40% more code. Smooth, almost free on the network, and clients can skip cafes far from their camera. This is the usual pattern in busier Roblox games. |
| C. Timer payouts, decorative customers | Pay every minute on a timer, with customers as pure decoration | Simplest, but the "$" pop would not match real coins. Rejected. |

The owner chose **B** on 2026-12-22, with the long run in mind: up to 48 cats once rescues arrive, the vote's ViewportFrames, and phone players.

## Decided by the owner in this conversation

- Customers come and go visibly, and dollar signs pop over the register when they buy.
- The cafe layout sketch: counter and register at the back, cats in the middle, furniture spots toward the front, customers entering from the open front.
- Approach B.
- The "$" is cafe flavour only. Everywhere else the currency is called coins.

## Design

### Build in two halves

- **3a: Menu, coins, customers, offline.** Playable on its own.
- **3b: Furniture.** Buying, placing, cat behaviour, furniture bonus.

Playtest and commit after each half.

### New files (following 6.2: split out when the feature is built)

| File | Studio location | Purpose |
|---|---|---|
| `src/shared/MenuConfig.luau` | ReplicatedStorage | Menu items: label, cost, coins per minute, order |
| `src/shared/FurnitureConfig.luau` | ReplicatedStorage | Furniture items, prices, placement spots (3b) |
| `src/server/EconomyService.luau` | ServerScriptService | Income, sale scheduling, purchases, offline pay, furniture placement |
| `src/client/CustomerClient.client.luau` | StarterPlayerScripts | Draws customers and "$" pops |
| `src/client/ShopClient.client.luau` | StarterPlayerScripts | Coin display, shop menu, away popup |

`CafeServer` also builds the counter, register, tables, and furniture spots, and calls into `EconomyService` on join and leave. The cat furniture behaviour goes in `CafeServer`'s `pickTarget`, because cat movement lives there today.

### Save data changes

| Field | Default | Notes |
|---|---|---|
| `ownedMenu` | `{ DripCoffee = true }` | `[itemId] = true`. Older saves get it from the top-level fill. |
| `ownedFurniture` | `{}` | `[itemId] = true` (3b) |
| `furniture` | `{}` | Already exists and unused. Becomes `[spotId] = itemId` for placements (3b). |

`version` stays 1, because nothing changes meaning: the `furniture` field was always empty. Coins are saved as whole numbers. Fractions of a coin earned but not yet paid live only in memory, and are paid out (rounded down) when the player leaves, before the final save.

### Income

- **Base rate** = the sum of `coinsPerMinute` for owned menu items.
- **Online rate** = base × (1 + happy bonus + furniture bonus).
  - Happy bonus: +5% for each cat whose `Mood` attribute is `"Happy"`, up to +25%. Only Cat's Choice produces Happy.
  - Furniture bonus: +2% for each cat whose favourite furniture is placed, up to +10%. Works in both modes (3b).
- The server adds income to an in-memory `pending` amount once a second, using the current rate, so bonuses take effect within a second.
- Income builds wherever the owner is standing. The owner does not need to be in their cafe.

### Customers and sales

**Server (EconomyService), per cafe:**
- It schedules a visit when the last one was long enough ago and fewer than 3 customers are inside.
- Visit interval: 30 seconds with one menu item, 4 seconds shorter for each extra item, never below 14 seconds. With the starter coffee at 2 coins a minute, that is about 1 coin per sale.
- A visit record holds: cafe slot, visit id, colour index, the server time it reaches the register, and whether it then sits at a table (about 50%, and which table) or leaves.
- The server fires `CustomerVisit` to all clients with that record, using `workspace:GetServerTimeNow()` timestamps.
- At the register time, the server pays: `amount = floor(pending)`, `pending -= amount`, adds `amount` to coins, and fires `CustomerSale(slot, visitId, amount)` to all clients. If the amount is 0, it still fires, and clients show no pop.
- When the owner leaves, scheduling for that cafe stops and its visits are dropped.

**Client (CustomerClient):**
- Builds a block-part figure in one of a few colours: body, head, no face detail.
- Walks it along a fixed path: from the grass in front of the cafe to the register, timed to arrive at the server's register time. It waits there about 2 seconds, then goes to its table and sits 10–20 seconds, or walks back out. Then it is destroyed.
- On `CustomerSale`, it shows "$ +N" rising from the register and fading, in the same style as the petting hearts.
- It skips visits and pops for cafes more than about 150 studs from the camera.
- Customers are visual only. They cannot be clicked and they do not collide.

### Offline earnings

- Read straight after `PlayerData.load` returns, before anything can yield or save: `away = clamp(now - data.lastSeen, 0, 8 hours)`.
- `offline = floor(base rate × 0.5 × away minutes)`, with no bonuses. Add it to coins and set `data.lastSeen = now` in memory.
- Coins and `lastSeen` are saved together in one `UpdateAsync`, so a return is paid once. If a save fails, both roll back together. Two servers loading the same player is the known missing session lock, fixed in step 8.
- New saves start with `lastSeen = os.time()`, so a brand-new player gets nothing offline.
- The client asks for the result once on startup and shows "While you were away" with the time away and the coins, but only if the coins are 1 or more.
- **Studio-only test hook:** `CatConfig.STUDIO_FAKE_AWAY_SECONDS` (nil by default). When set and running in Studio, it is used in place of the real time away. It must be removed before release (section 9).

### Purchases

- `BuyItem(category, itemId)`. Category is `"Menu"` or `"Furniture"`.
- The server checks: argument types, that the category and item exist, not already owned, enough coins, and a rate limit (same pattern as `DressUp`'s `allowRequest`).
- On success: subtract the cost, mark it owned, update `leaderstats.Coins`, and reply with the new state. On failure: reply with a short reason, such as "Not enough coins" or "Already owned". Nothing changes.
- Each item can be owned once.

### Furniture (3b)

- Three fixed spots toward the front of the room. Any owned piece can go in any spot.
- `PlaceFurniture(spotId, itemId or nil)`. The server checks that the player owns the item and the spot is valid. Placing a piece that is already in another spot moves it. `nil` empties the spot.
- The server builds placeholder furniture models in the owner's cafe folder.
- **Cats:** when choosing where to walk, a cat goes to its favourite piece if placed (about 40% of the time), or to another placed piece (about 15%), and rests there twice as long. Curious cats visit furniture more often. These numbers go in `CatConfig.Personalities`.
- A cafe with no furniture behaves exactly as it does today.

### UI (ShopClient)

- **Coin pill:** at the top of the screen, showing coins and coins per minute. It updates on every sale and purchase. `leaderstats` alone is hidden on phones.
- **Shop button:** next to the existing dress-mode button. It opens a panel with **Menu** and **Furniture** tabs.
  - Menu rows: name, "+N/min", cost, and a Buy button, or an "Owned" label.
  - Furniture rows: name, cost, Buy. Owned pieces show three spot buttons (1, 2, 3) and a Remove button.
- Large buttons, readable on a phone, never relying on colour alone (section 7).
- **Away popup:** a card with an OK button.

### Other changes

- **Remove the 1 test coin from petting** (Known issues). Petting stays as a free, cosy action.
- **New remotes:** `BuyItem`, `PlaceFurniture`, `CustomerVisit`, `CustomerSale`, `ShopResult`, and a `GetEconomyState` RemoteFunction (owned items, coins, rate, away result). Add them to section 6.4.

## Proposed numbers (all tunable)

| What | Value |
|---|---|
| Menu prices and income | As in 4.4: 0/2, 100/3, 300/6, 800/12, 2,000/25 |
| Furniture prices | Bed 150, Sofa 300, CatTree 500 |
| Visit interval | 30 s, minus 4 s per extra menu item, minimum 14 s |
| Customers inside at once | 3 |
| Table chance and sit time | 50%, 10–20 s |
| Offline | 50% of base, cap 8 h, no bonuses |
| Draw distance for customers | 150 studs |

## Testing

All of section 9, plus the "Done when" lists in 4.4 and 4.5. Specifically:
- Buying removes the right coins and raises the rate. Buying with too few coins, buying twice, a fake id, or a wrong type is rejected with nothing changed.
- Sales land on the register in time with the figure, and the coin total matches the pops.
- Offline: using the Studio hook, check a short absence and an absence over 8 hours (capped), and that the popup shows once. "Paid once per return" across a real rejoin needs real saving, so it waits for publishing. In Studio every join starts from fresh temporary data.
- Two players: each sees the other's customers when nearby. A visitor cannot buy or place for the owner.
- A phone-sized screen in the device emulator.
- Real saving across rejoins still waits for publishing.

## Later, not in this step

- **Move cat movement to the client** using the same schedule-and-draw pattern, before step 4 adds more cats, if a full-server test shows it's needed.
- **`Player.Presence`:** current Roblox guidance is to start gameplay once `player.Presence` is `Connected`, because phone players can see a pre-roll ad while loading. The join flow in `CafeServer` should adopt it. That's a separate small fix.

## Builder's calls

Customer colours and figure shape, exact path points, pop styling, panel layout details, and the exact rate-limit numbers.
