# Owner's Design Choices

This page collects the design decisions the project owner made personally, and why each one makes the game better. It only lists choices marked **Decided** in `docs/PROJECT.md` or made by the owner during development. Suggested defaults (marked Proposed) are left out, even where the owner has accepted them.

Last updated: 2026-12-22. Technical and engineering decisions are in `TECHNICAL-CHOICES.md`.

---

## The kind of game this is

### Every cat is a character
**Choice:** Cats have personalities, outfit preferences, and furniture preferences.
**Why it works:** Collecting games are easy to forget when every unit is a reskin. A shy cat that hugs the walls, or a clingy one that follows you around, gives players a reason to remember names and pick favourites. That is what makes the adoption goodbye matter later.

### Mood is the only need, and only when you want it
**Choices:**
- Mood is the only cat need, and it only applies in Cat's Choice mode.
- There is no hunger, sickness, breeding, or decay.

**Why it works:** Pet games often turn into chore lists that punish a player for missing a day. Limiting cats to one need, and letting the player switch it off, keeps the game cozy and phone-friendly. It's a game you return to because you want to, not because something is starving.

### No cat friendships or rivalries
**Choice:** Cats don't form relationships with each other.
**Why it works:** It keeps the focus on the player's bond with each cat and avoids a hidden system players would have to manage. It also keeps the scope realistic.

### Rare cats exist, but money can't buy them
**Choices:**
- Rare cats exist.
- They come only from rescuing strays.
- They are never sold for Robux, now or in any future monetisation.

**Why it works:** Rarity gives rescues a little thrill. Never selling it keeps the game fair for younger players and players who can't spend, and avoids the pay-to-win reputation that sinks trust in many Roblox games.

---

## Dress-up

### Two modes, one toggle
**Choices:**
- A toggle switches between two modes.
- **Cat's Choice:** outfits affect mood, and cats throw off only what they dislike.
- **Free Style:** cats wear anything, mood is off, and nothing is thrown off.

**Why it works:** It serves two kinds of players with one feature. Puzzle-minded players get a light "learn what each cat likes" challenge, and players who just want to make something cute aren't stopped by rules. Neither is told they're playing wrong.

### Layering instead of slots
**Choice:** A cat can wear several items at once. Each item toggles on and off on its own, with no Head, Face, Neck, or Back slots. Chosen on 2026-12-22, replacing an earlier proposal of one item per slot.
**Why it works:** It is more playful and more expressive. A hat with glasses and a cape is funnier than one item at a time. It also makes the daily vote more varied, because more combinations exist.

### A happy cat pays a bonus
**Choice:** Making a cat happy earns bonus coins.
**Why it works:** It rewards paying attention to a cat's taste without punishing anyone who ignores it. A positive nudge only, matching the cozy rule.

---

## The cafe and its economy

### Your own cafe, open to friends
**Choices:**
- Each player has their own cafe.
- Friends can visit it.

**Why it works:** Ownership makes decorating and dressing worth the effort, and visiting gives players an audience to show it off to. Both are strong reasons to come back and to invite friends.

### A shared world between cafes
**Choice:** One shared grass ground under all the cafes, so players can walk between them. Requested on 2026-12-22 during the first two-player test.
**Why it works:** Cafes stop feeling like separate islands. Walking over to a friend's cafe is the simplest form of visiting, and it works before the Visit menu exists.

### An automatic cafe that earns while you're away
**Choices:**
- Players buy menu items, which are made and served automatically.
- The cafe earns while the player is offline.
- Hands-on cooking is not in the MVP.

**Why it works:** It fits short phone sessions. A player can drop in for five minutes, collect, dress a cat, and leave. Leaving cooking for later keeps the MVP focused on what's unique: the cats.

### Customers you can see
**Choice:** Little customers come and go, and dollar signs pop over the register when they buy. Chosen on 2026-12-22.
**Why it works:** Income becomes something the player watches happen instead of a number ticking up. The cafe feels alive, and the moment you earn is visible and satisfying.

### Plain numbers, no rates
**Choice:** The coin counter shows only your coins, such as "57 coins", and each shop item shows what it adds as "$3". No "coins per minute" anywhere. Chosen on 2026-12-22.
**Why it works:** "Per minute" reads like a spreadsheet. A plain total and a simple "$3" feel like a cafe, and the customers and "$" pops already show the money coming in.

### Built for the long run
**Choice:** The server decides each sale, and each player's device draws the customers (approach B). Chosen on 2026-12-22, with the full plan in mind: up to 48 cats per server, the vote's previews, and phone players.
**Why it works:** Movement stays smooth and cheap on the network, and the money stays safe on the server. It costs a little more work now in exchange for not rebuilding later.

### Furniture preferences with no penalty
**Choices:**
- Cats have favourite furniture.
- Ignoring a favourite never costs anything.

**Why it works:** It gives decorating a purpose and makes cats feel opinionated, while keeping the promise that nothing in the game is a chore.

---

## Rescues and adoption

### Rescue strays
**Choice:** New cats come from rescuing strays.
**Why it works:** Every cat arrives with a small story: you earned its trust. That's warmer than buying a cat from a shop.

### Befriending by sneaking, treats, and mini games
**Choices:** Strays hide in a parking lot, by a dumpster, and in a mini forest. You sneak up slowly; running scares them off. A heart meter, like a Pokémon friendship meter, fills as the stray learns to like you. Treats bought with coins calm a skittish stray. Mini games add hearts, and each stray has a favourite you can guess from how it behaves.
**Why it works:** Earning trust is something you do, not a button you press three times. Being gentle is the whole skill, which fits a cozy game, and nothing punishes a slow player: a stray never leaves.

### Four very easy mini games, played up close
**Choices:** Slow blink, Feather wand, Treat toss and Chin scratches. Each plays in a close-up of the real stray, with a small instruction strip at the bottom. They're very easy and mostly untimed; only Feather wand has a clock, and it starts at the first pounce. A good game earns 2 hearts, okay earns 1. A missed game costs nothing, and you can play again after a 10-second wait.
**Why it works:** The games are about being gentle with a nervous cat, not about skill, so younger players are never shut out. Playing with the cat you're befriending, rather than a picture of it, makes every game part of the rescue.

### A favourite you learn by watching
**Choice:** Each personality has a favourite game (Shy: slow blink, Chaotic: feather wand, Clingy: chin scratches, Lazy: treat toss, Curious: any). It's never named. Playing it adds half a heart, the hearts sparkle, and the result says the cat loved it.
**Why it works:** Watching the stray's act and reading its hint pays off, which rewards the attention the rescue is built around, and it's a small discovery rather than a rule to memorise.

### Cafes ring the rescue park
**Choice:** The six cafes stand in a ring with their open fronts facing a park in the middle, where the parking lot, dumpster and mini forest are.
**Why it works:** A rescue is a short walk out your own front door, and every player's cafe is equally close to the strays.

### Strays act out their hint
**Choice:** Every few seconds a stray does what its hint says: chasing a leaf, watching you, rubbing its cheek, flopping over, looking around.
**Why it works:** Players learn a cat's personality by watching it, not just reading a banner, which also prepares them to guess its favourite mini game.

### Your stray is yours alone
**Choice:** Each player sees only their own stray.
**Why it works:** Nobody can steal a stray you've spent ten minutes befriending, and two friends rescuing side by side never compete.

### Rarer cats take more trust
**Choice:** Four rarities. Common and Uncommon need 5 hearts, Rare needs 7, and Legendary needs 10. A Rare or Legendary stray is announced as "a very special cat".
**Why it works:** Rare cats feel special because they take longer to win over, not because they earn more. Rarity stays about looks.

### Boys and girls, "they" until you know
**Choice:** Each stray is a boy or a girl, rolled with its rarity. Until it trusts you it's "they"; the naming window says "It's a girl!" or "It's a boy!", and from then on it's he or she. The album will show which coat-and-gender pairs you've rescued.
**Why it works:** Finding out is a small reveal at the best moment, and it gives collectors a reason to rescue an orange boy as well as an orange girl.

### A naming card that celebrates the cat
**Choices:** The naming card shows a little photo of the cat on a pink cushion, its rarity, coat, personality and where it was found. A warm line says the cat likes or trusts you ("She sniffed your hand and started to purr. She trusts you now."), never that the player was chosen.
**Why it works:** The moment of trust feels earned and personal, without suggesting the cat belongs to the player alone.

### A long name list you can search
**Choice:** Names come from a list of 200, with 9 suggestions and a "Search for a name…" box, instead of free typing.
**Why it works:** Players can check whether their favourite cat name is there, and every name is safe to show to other players without text filtering.

### Adoption is a kind goodbye
**Choices:**
- Customers apply to adopt, and the player accepts or denies each application.
- Every applicant is a good home. There are no trick or bad applications.
- An adopted cat stays in the player's album.
- Accepting pays coins.
- Players can lock as many cats as they like, and locked cats never get applications.

**Why it works:** This is the emotional heart of the game. The player is always in control. No cat is ever taken, and no choice is a trap. Saying goodbye feels sweet rather than like a loss, because the cat goes somewhere good and is remembered in the album. Unlimited locks mean a player never has to give up a favourite.

---

## The player and the community

### Your own avatar
**Choice:** Players use their own Roblox avatar, plus cafe outfits.
**Why it works:** Players keep the identity they've already built on Roblox, and the cafe outfits add a theme on top.

### A daily cutest-cat vote
**Choices:**
- Players vote on the cutest cat outfit each day.
- Each entry shows the cat on a cat cafe background.
- Votes are always anonymous to players.

**Why it works:** It gives dress-up an audience and a daily reason to return. Anonymous voting prevents grudges, pressure, and vote-trading between friends, which keeps the community friendly.

---

## Decisions about what to wait on

### Visitor petting comes with the visitor experience
**Choice:** Visitor petting is handled later, alongside the Visit menu, instead of being patched in now. Decided on 2026-12-22.
**Why it works:** Visiting gets designed as one complete experience, rather than in pieces that might not fit together.

### Free furniture placement comes later
**Choice:** Furniture goes in three fixed spots for now. Placing it anywhere, with moving and rotating, becomes its own step after the MVP. Decided on 2026-12-22.
**Why it works:** The fixed spots already work and are tested, so the game moves on to rescues sooner. Free placement needs its own phone controls and rules about where pieces fit, and deserves to be designed properly rather than rushed.
