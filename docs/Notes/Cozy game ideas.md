# Cozy game ideas

Research and ideas, 2026-12-25 (asked for by Kevin). **Status:** Kevin said go ahead with all of these the same day, in small pull requests. He dropped the solstice gift exchange: he thinks the solstice ending is bad, so build nothing more on it. Ideas 1 and 8 are built (PR #417). The rest is handed to Christian and his Claude (see Handoff). See [[Home]].

Based on reviews, wikis and store pages read through search summaries, not on playing the games. "Today" lines were checked in the code, not in play.

## What the other games teach

| Game | What works | What to avoid |
|---|---|---|
| Animal Crossing: New Horizons | Small tasks with small rewards; a museum that fills up; a predictable routine that soothes. Its 3.0 update (January 2026) added a hotel whose guest rooms you decorate to a theme | Villagers who repeat themselves; daily chores that turn tedious; fear of missing out |
| Stardew Valley | Friendship that pays back: recipes by mail, scenes, a three-night Night Market | Festivals you miss for good by arriving late |
| Coffee Talk | Regulars with ongoing problems, who meet each other over a drink | Drinks that hardly change the story |
| Spiritfarer | Caring for someone with daily chores makes you love them | Long stretches of chores between the good moments |
| Bear and Breakfast | Charm, art, music | Repeated "build this, fetch that" quests; a slow start |
| Winter Burrow | Winter mood, a bittersweet story, playing at your own pace | Short and linear |
| Travellers Rest | Running a tavern and decorating it | Recipes that lost their depth; a thin story |

Project Horseshoe's report on coziness names three things: safety, abundance and softness, with no time pressure or harsh penalties.

**For us:** we already have plenty of activities. The gap is people and consequences: reasons to care who comes in, and things that remember what you did.

## Handoff to Christian's Claude (Kevin, 2026-12-25)
Kevin asked for Christian's Claude to continue with the rest, the inn ideas (3, 4, 5, 7, 9) included. Nothing is started on any of them, so there is no half-done work to pick up.

- **Order:** 3 and 4 together, then 5, 7 and 9. 2 and 6 are in the town: Christian decides if and when. One small pull request each, a short spec in `docs/superpowers/specs/` first.
- **Not wanted:** the solstice gift exchange, or anything more built on the solstice ending. The ending itself is unchanged; Kevin has not said what should replace it.
- **Left to try by hand:** a whole night with guests' letters and "Patient guests" on.

Where to start in `godot/scripts/`:
- **3, writing ahead:** `morning_tally.gd` makes tomorrow's plan (`NightEvents.make_plan`, the forecast) and `Guests.reset_guests` picks who comes. Today nobody is chosen until the night starts, so the guest on the card must be saved with the plan.
- **4, who sits together:** `Guests.reset_guests` gives seats by `PREF`; `story.gd` already has groups, chats and quarrels (`make_group`, `mediate`).
- **5, the cabinet:** `nb_collection.gd` `rows()` for the count, `inn_dress.gd` for the model, [[Inn layout]] for where it may stand.
- **7, the snowman:** `snowballs.gd`, the fixed one in `inn_dress.gd` (`Item_snowman`), the guest's `snowman` costume.
- **2, friendships:** `g.townMet`, `TownLife.talk` and `TownFolk.talk_lines`; `quests.gd` already runs step-by-step stories for the inn's residents.

## Ideas, best first

### 1. Letters from guests that really arrive (small, Kevin)
- **Today:** the morning page can say "A letter from Hollis is waiting by the road" (the mailbox stands outside the fence by the gate since 2027-01-01), but the mailbox reads a fixed list of its own (`driveway.gd` `MAIL`). Guests' letters go into `g.mail` (`morning_tally.gd`), which nothing reads, and stop after three. This is a bug as much as an idea.
- **Add:** the mailbox gives you that guest's letter and its gift. Later: a recipe, a photo or a seed of the next visit.

### 2. Townsfolk you become friends with (large, Christian)
- **Today:** regulars' lines change with the nights you have met (`g.townMet`), but there are no favours, gifts or stories. Inn residents already have quest lines (`quests.gd`).
- **Add:** each regular gets one short story of three or four steps, a favourite food you can bring, and a thank-you: a recipe, a decoration, or a night as your guest. Start with three people, not everyone.

### 3. Guests who write ahead (medium, Kevin)
- **From:** Animal Crossing's hotel requests.
- **Add:** some mornings a card says who is coming tomorrow and what they hope for: "Two of us, our anniversary. She loves the window seat and berry pie." You have the day to cook, tidy, decorate and light candles, and they notice what you did. No penalty for ignoring it.
- **Why:** it makes decorating and baking matter, and it is a small test of the town inn's rooms.

### 4. You choose who sits together (medium, Kevin)
- **From:** Coffee Talk.
- **Today:** seats are given out by preference on their own.
- **Add:** at the door, show a guest to a seat. Some pairs become friends, settle an old quarrel or start a song, and later nights remember it.

### 5. A cabinet of curiosities (medium, Kevin)
- **From:** Animal Crossing's museum.
- **Today:** the notebook counts collections, but few of them can be seen in the room.
- **Add:** a glass cabinet with about 24 small finds from the yard, road, lake and town: an owl feather, a fossil in a river stone, an old ski badge. Professor Elspeth says a line about each. It gives walks and stops on the drive a purpose.

### 6. Lantern market in the town square (large, Christian)
- **From:** Stardew's Night Market.
- **Add:** a few nights each winter, stalls, music, hot chestnuts and one-off decorations, and it comes round again so nobody misses out.

### 7. Build your own snowman (small to medium, Kevin)
- **From:** Animal Crossing's snowboys.
- **Today:** snowballs can be thrown, a fixed snowman stands in the yard, and a snowman can turn up as a guest.
- **Add:** roll the balls bigger, stack them, dress it with a hat and scarf from the wardrobe. Build a good one and that guest may knock one night, looking like yours.

### 8. A gentle mode (small, Kevin)
- **Today:** guests' patience runs down, and no setting to slow it was found.
- **Add:** "Take your time" in Settings: patience falls much slower, or not at all. The report on coziness and reviews of slow games both point this way.

### 9. Board games by the fire (medium, Kevin)
- **Today:** none in the game.
- **Add:** checkers with a guest, who talks while you play. The conversation is the reward, not winning.

## Not worth copying
- Real-time clocks, daily streaks or anything you can miss for good.
- Tools that break, or crafting for its own sake.
- More fetch quests, or more mini-games before the people have more to say.
- Online play: far too large before the 2027 release.

## Suggested order
1 and 8, then 3 and 4: all at the inn, and 3 and 4 teach us what the town inn needs. Then 5, 7 and 9. 2 and 6 are in the town, so Christian has a say first.

## Sources
- Animal Crossing: [update 3.0](https://animalcrossing.nintendo.com/new-horizons/update-3-0/), [why play daily for two years](https://www.gamesradar.com/why-i-played-animal-crossing-new-horizons-every-day-for-two-years), [developers on its design](https://thenextweb.com/news/we-got-5-game-devs-to-explain-why-animal-crossing-is-so-damn-good), [the museum](https://kotaku.com/i-love-animal-crossing-new-horizons-museum-1842798339), [disliked things](https://www.sportskeeda.com/esports/4-disliked-things-animal-crossing-new-horizons), [snowboys](https://play.nintendo.com/news-tips/tips-tricks/how-to-make-a-snowboy-acnh/)
- Stardew Valley: [Friendship](https://stardewvalleywiki.com/Friendship), [Night Market](https://stardewvalleywiki.com/Night_Market)
- Coffee Talk: [Steam](https://store.steampowered.com/app/914800/Coffee_Talk/), [RPGFan](https://www.rpgfan.com/review/coffee-talk/), [TechRaptor](https://techraptor.net/gaming/reviews/coffee-talk-review)
- Spiritfarer: [RPGFan](https://www.rpgfan.com/review/spiritfarer/), [One last journey](https://engineered.at/articles/one-last-journey)
- Bear and Breakfast: [TheSixthAxis](https://www.thesixthaxis.com/2022/09/15/bear-and-breakfast-review/), [Vice](https://www.vice.com/en/article/bear-and-breakfast-review-too-slow-boring/)
- Winter Burrow: [Nintendo Life](https://www.nintendolife.com/reviews/switch-eshop/winter-burrow), [ComicBook](https://comicbook.com/gaming/review/winter-burrow-review)
- Travellers Rest: [Steam](https://store.steampowered.com/app/1139980/Travellers_Rest/)
- Coziness: [80 Level on the design of coziness](https://80.lv/articles/using-coziness-in-game-design), [summary of the Project Horseshoe report](https://pixelpoppers.com/link/d64e95/group-report-coziness-in-games-an-exploration-of-safety-softness-and-satisfied-needs)
