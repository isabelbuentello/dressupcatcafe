# Cat Cafe

*Working title.*

A cozy Roblox game: rescue cats, dress them up, and find them homes from your own cat cafe.

Each player runs their own cafe. Cats have names, personalities, and opinions about what they wear. The cafe earns coins on its own, customers apply to adopt your cats, and once a day everyone votes for the cutest dressed-up cat.

## Status

In development, not yet published.

| Step | Status |
|---|---|
| 1. Cafe, cats, saved data | Built |
| 2. Dress-up and petting | Built |
| 3. Economy (menu, coins, furniture) | Built |
| 4. Rescues and adoptions | Rescue (4a) and mini games (4b) built; adoptions planned |
| 5. Player cafe outfits | Planned |
| 6. Daily cutest cat vote | Planned |
| 7. Story regular | Planned |
| 8. Polish and release | Planned |

The full plan, with detailed status and test results, is in [`docs/PROJECT.md`](docs/PROJECT.md).

## Layout

```
src/
  server/   scripts in ServerScriptService
  client/   scripts in StarterPlayer.StarterPlayerScripts
  shared/   modules in ReplicatedStorage
tests/      unit tests, mirrored in ServerStorage.UnitTest
docs/
  PROJECT.md             game design, build order, status, and tests
  DESIGN-CHOICES.md      product choices the owner made
  TECHNICAL-CHOICES.md   technical choices and why
  superpowers/           design specs and build plans
```

The `.luau` files mirror the scripts in the Studio place. The place file itself is not in this repo. Section 3 of `docs/PROJECT.md` maps each file to its spot in Studio.

## Running it

1. Open the place in Roblox Studio.
2. Press Play for a solo test, or choose **Server & Clients** with 2 or more players to test several cafes at once.

The cafe and cats are built by script when a player joins, so they only appear during a playtest. Saving uses data stores, which only work once the place is published. Until then, each test runs with temporary data.
