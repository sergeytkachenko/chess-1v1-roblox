# Roblox genres, hit case studies and retention design (state: 22 Dec 2026)

Reading notes for the writer:
- CCU = concurrent players. "Average" and "peak" differ enormously on Roblox. Peaks in the millions are short spikes around scheduled events; averages are the honest measure.
- Third-party trackers (ROLearn, CCUCheck, Bloxodes, StatRoblox, Creator Exchange, Pretrend, Baseplate) poll public counts and cover different sets of games, so they disagree by a few percent to tens of percent. Genre is self-declared or tracker-assigned. Baseplate explicitly refuses to quote single-poll peaks because some "look like counting glitches" — [Baseplate](https://baseplate.tools/en/journal/roblox-market-report-november-2026)
- Several trackers sell tools to developers and have an interest in optimistic framing.
- Most quotes come from page extracts, not from complete readings of every page.

## 1. Which genres and games grew most in 2025-2026? Which are saturated, declining or underserved?

### Takeaway
Simulation dominates and grew most in absolute terms (about 40% of play), but it is also by far the most crowded. Proportionally, sports, strategy and survival grew faster than their number of games suggests. Hits now rise in weeks and fade in weeks, and the late-2026 theme waves are "steal/collect", "+1", ragdoll/physics and, unexpectedly, chess.

### Cited Findings

**Platform backdrop**
- Q3 2026: 138M DAU (+12% QoQ, -9% YoY); nearly 34B hours (+17% QoQ, -15% YoY); Q4 bookings guided to -10% to -15% YoY. The platform is below its 2025 peak — [Roblox Q3 2026 shareholder letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm)
- "By the end of Q3, about 40% of the weekly RFY top 100 games ranked by impressions were created in the last three months" (official; RFY = Recommended For You) — [same letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm)
- Over 80% of the top 100 games by hours used AI tools to speed up creation (official, "past month" as of late Oct 2026) — [same letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm)
- Age-checked DAU, end of Sept 2026: 34% under 13, 37% 13-17, 29% 18+ — [same letter](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm)
- Roblox says younger players favour shorter-form games they enjoy and move on from; older players favour deeper games they return to; ranking is increasingly age-aware (Sept 2026) — [RDC 2026 post](https://about.roblox.com/newsroom/2026/09/rdc-2026-the-world-needs-more-play)

**Biggest games, November 2026, average CCU (peak in brackets)** — [ROLearn Nov 2026](https://rolearn.dev/trend-reports/roblox-market-report-2026-11)

| Game | Genre | Nov avg | Highest reading |
|---|---|---|---|
| Steal An Egg (created 25 Jul 2026) | Simulation | 791K (Oct: 1.33M) | 7.69M |
| Brookhaven RP | Roleplay | 356K | 676K |
| Blox Fruits | RPG | 276K | 722K |
| Adopt Me! | Roleplay | 230K | 1.05M |
| Throw Food For Animals (created 18 Sep 2026) | Simulation | 221K | 2.45M |
| Murder Mystery 2 | Survival | 202K (Oct: 404K) | 631K |
| 99 Nights in the Forest | Survival | 161K | 1.44M |
| RIVALS | Shooter | 146K | 470K |

- Independent trackers give near-identical November averages (e.g. Steal An Egg 791-792K) — [Baseplate](https://baseplate.tools/en/journal/roblox-market-report-november-2026), [Bloxodes](https://bloxodes.com/stats/reports/roblox-november-2026)
- Official 2026 hit list: Steal An Egg launched 25 Jul and peaked above 14M CCU on 19 Sept. Four of the year's top games by CCU were created in Dec 2025 or 2026: +1 Speed Keyboard Escape, Escape Tsunami for Brainrots!, Kick a Lucky Block, Steal An Egg (15 Dec 2026) — [Roblox Replay 2026](https://about.roblox.com/newsroom/2026/12/the-2026-roblox-replay-what-players-searched-wore-and-watched-and-what-comes-next)
- New in Nov 2026 (monthly avg): Hyper Realistic Ragdoll 90K, One Block Horrors But Gun 51K, 100 Miles Down the River 43K, Ragdoll Soccer 43K, Survive Your Ideas 39K, Crash Engine 36K, untitled monkey game 33K — [ROLearn Nov 2026](https://rolearn.dev/trend-reports/roblox-market-report-2026-11)

**Genre table, November 2026 (ROLearn; games averaging 50+ CCU)** — [ROLearn crowding data](https://rolearn.dev/insights/unsaturated-roblox-game-genres-2026)

| Genre | Players | Games 50+ | Median game | Top-10 share | vs May | New games that hit 2k / 10k | Share held by new games |
|---|---|---|---|---|---|---|---|
| Simulation | 6.21M | 3,364 | 257 | 24.6% | +73% | 1,509 / 420 | 80% |
| Survival | 2.00M | 935 | 273 | 38.3% | +43% | 299 / 79 | 47% |
| Roleplay | 1.37M | 665 | 190 | 58.1% | +1% | 75 / 18 | 17% |
| Action | 1.18M | 723 | 268 | 27.1% | +30% | 136 / 33 | 49% |
| RPG | 664K | 223 | 363 | 70.5% | -26% | 54 / 6 | 12% |
| Obby/platformer | 660K | 1,012 | 157 | 23.8% | +2% | 203 / 24 | 53% |
| Shooter | 563K | 312 | 275 | 50.5% | +16% | 50 / 12 | 38% |
| Sports/racing | 512K | 282 | 247 | 48.3% | +161% | 70 / 14 | 57% |
| Party/casual | 493K | 491 | 221 | 23.5% | +40% | 153 / 37 | 68% |
| Strategy (includes board games) | 463K | 207 | 329 | 65.6% | +83% | 50 / 5 | 30% |
| Adventure | 295K | 315 | 182 | 41.9% | -6% | 71 / 13 | 53% |
| Puzzle | 89K | 114 | 187 | 59.3% | +53% | 38 / 6 | 73% |

- Supply vs demand index, week of 23-29 Nov 2026 (share of players / share of new games x100; above 100 = more players per new game): Strategy 210, Roleplay 207, Survival 190, RPG 184, Simulation 112, Sports 112, Obby 97, Shooter 88, Puzzle 86, Action 67, Party 57, Adventure 29, Social 17 — [CCUCheck Genre Index](https://ccucheck.com/reports/genre-index/2026-11-23)
- Counterpoint: on a same-games basis (games tracked in both the first and last full weeks of November) total play fell 12.5% and, among genres above 1%, only Roleplay grew. Growth comes from new games replacing faded ones — [Baseplate](https://baseplate.tools/en/journal/roblox-market-report-november-2026)
- Ragdoll/physics wave: 428 games created since October with "ragdoll", "physics" or "crash" in the name went from a combined 152K avg (2-8 Nov) to 425K (23-29 Nov) — [Baseplate](https://baseplate.tools/en/journal/roblox-market-report-november-2026)
- "+1 ..." title format: 222 tracked games, 194.6K live players, labelled SATURATED (22 Dec 2026) — [Pretrend](https://pretrend.app/theme/plusone)

**Speed of fade**
- Newzoo describes "increasingly rapid rise-and-fade dynamics": Grow a Garden left the top 10 by Dec 2025; Steal a Brainrot monthly visits fell ~30% from August to December 2025 — [Newzoo](https://newzoo.com/articles/top-roblox-experiences-2025)
- +1 Speed Keyboard Escape monthly average: Mar 8.8K, Apr 15.3K, May 85.1K, Jun 354K, Jul 471.5K, Aug 347K, Sep 199K, Oct 114K, Nov 27.9K (2026) — [Bloxodes](https://bloxodes.com/stats/games/1-speed-keyboard-escape-candy-chocolate-9584852943)
- Escape Tsunami For Brainrots: ~2.7K CCU on 22 Dec 2026 despite 5.8B lifetime visits; 83% likes — [Profitable](https://profitable.app/roblox/games/escape-tsunami-for-brainrots)
- "The Hollow": best day 98K avg (1 Nov) to 151 players by 24-30 Nov — [Baseplate](https://baseplate.tools/en/journal/roblox-market-report-november-2026)

### Inferences
- Saturated for a beginner: brainrot/steal/pet simulators, "+1" clones, generic obbies (1,012 games for 660K players; smallest median of the big genres). Simulation still generates most new hits (420 of 714 new 10K games), but mostly because most games are made there.
- Relatively underserved by the numbers: Strategy (including board games) and co-op Survival. Roleplay and RPG look good on ratio, but old giants hold most of the players and the content burden is unrealistic for one person.
- Roblox's own discovery guidance is to add your own spin to a trend rather than copy it — [Discovery docs](https://create.roblox.com/docs/discovery)

### Gaps
- No official Roblox genre figures found. "Unsaturated genre" articles conflict: an older cached version of the ROLearn page used unsourced "opportunity scores" (survival, sports, puzzle, racing) while the December version uses measured data. Use only the measured table.
- High players-per-game does not prove that a new entrant will find it easier.

## 2. What do the case studies show?

### Takeaway
The recurring pattern is a very simple, instantly readable loop prototyped in days to 3 months by 1-3 people, which then got a team and live operations only after it showed traction. "Solo hit" stories nearly always include an experienced partner joining early.

### Cited Findings

| Game | First build | Team | Core loop | Why it spread |
|---|---|---|---|---|
| Grow a Garden (26 Mar 2025) | "a few days", by a 16-year-old | 1, then ~12-20 studio staff | buy seed, plant, grow (also offline), sell, better seed | offline growth, timed shop, weekly updates |
| 99 Nights in the Forest (Jun 2025) | 3 months (planned as 1 week) | 3 core + 1 artist + 1 animator | co-op: gather, keep the fire alive, survive nights | friend groups, monster/tension, known trend remixed |
| Steal a Brainrot (16 May 2025) | not found | not verified | buy characters, earn, steal/defend | YouTube/TikTok clips, memes, theft drama |
| +1 Speed Keyboard Escape (18 Jan 2026) | AI-assisted prototype by a non-developer | 1, then 2, then 6 within weeks | run = +speed, go further, repeat | TikTok/Twitch streams, no paid ads (claimed) |
| Steal An Egg (25 Jul 2026) | not found | not found | steal eggs, hatch, earn, train speed on treadmill, raid others | short risky rounds, 7-player servers |

- Grow a Garden: original made by a 16-year-old in a few days; Splitting Point partnered at about 500 CCU, added weekly updates; ~100K CCU within two weeks and 1M in about a month (developer's own recollection) — [GamesBeat interview](https://gamesbeat.com/janzen-madsen-interview). IGN quotes 1,000-2,000 CCU at the time of partnering and a 20-person team — [IGN](https://www.ign.com/articles/robloxs-grow-a-garden-towers-above-even-the-biggest-steam-games-but-you-probably-have-no-idea-what-it-is); GameDiscoverCo says about 1,000 CCU and around 12 staff — [GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu). (Minor conflict, same source person.)
- GameDiscoverCo's reading: the base idea already had stellar retention; the growth was in part "just" great live-service scaling — [GameDiscoverCo](https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu)
- NYT: first major Roblox game with offline growth; shops restock every five minutes; weekly drops; blind-box eggs; stealing — [NYT, Jun 2025](https://www.nytimes.com/2025/06/17/arts/grow-garden-roblox-record.html)
- 99 Nights: started March 2025, released June, peak 14M CCU. Previous projects took the team ~6 months. The three had over a decade on Roblox. Idea = "survive # of days" trend + Dead Rails + cosy forest — [Roblox Creator Spotlight](https://devforum.roblox.com/t/creator-spotlight-the-story-behind-99-nights-in-the-forest/4036940)
- Their advice: keep scope small and work quickly ("No developer has a 100% hit rate"); make something you'd play; imagine friends and YouTubers playing it; playtest often; watch players who don't know they are watched; make interactions feel instant on the client — [same](https://devforum.roblox.com/t/creator-spotlight-the-story-behind-99-nights-in-the-forest/4036940)
- Steal a Brainrot: launched 16 May 2025; YouTube clips 9 June, TikTok 15 June; >1M CCU by 30 June; 25.4M by 7 Oct 2025 (partner claims 25.8M, self-reported) — [How It Spread](https://howitspread.com/cases/steal-a-brainrot)
- +1 Speed Keyboard Escape: Loki made the first version with AI for his sister with no game-dev experience; Chichine, an experienced Roblox developer, joined; six people within weeks. Studio claims $20-30M in six months and zero paid advertising (unverified). Viewers' donations could trigger in-game effects, so streamers had a reason to return — [FluxGamer citing BFM](https://fluxgamer.com/roblox-keyboard-escape-secretverse-revenue-ai-prototype)
- Chichine had 10+ years on Roblox; first version in January, full release in March 2026 — [Enjoy Global citing Corriere](https://enjoyglobal.net/detail/news/2026102901)
- Analysis of why it works: no learning period, progress starts at once, constant feedback, satisfying sounds, friends race each other; ~9 min average playtime — [The Bloxline](https://www.thebloxline.com/articles/1-speed-keyboard-escape-has-become-one-of-roblox-s-biggest-games-here-s-why-it-works)
- Steal An Egg: group name "and Collect Rare Pets" makes the tile read as a sentence; 93% positive, 1.5B visits by 4 Sep 2026 — [fan wiki citing Roblox API](https://stealaneggguide.wiki/guides/who-made-steal-an-egg)

**The counter-sample: small developers whose games did not take off**
- Solo ex-Krafton producer: two games, four months, $929 spent, 188 Robux (~$0.66) earned. Game 1: 24,300 plays, D1 1.8% (3.73% after adding a win condition), 6 min sessions. Game 2: D1 4.11%, 10.4 min sessions. Lessons: validated idea, 30-day scope, kill fast; AI encourages scope creep — [devlog, Jun 2026](https://clararhee.com/blog/two-games-four-months-66-cents)
- Two-year project: 13K visits, zero CCU, 35K Robux of ads lost. 70% would not wait a minute in the queue; of those who joined, almost all fell into the void — [DevForum, Sep 2025](https://devforum.roblox.com/t/i-worked-on-a-project-for-2-years-it-failed/3919166)
- In the replies another team says success came after many failures with one rule: make a game for an audience that exists (self-reported) — [same thread](https://devforum.roblox.com/t/i-worked-on-a-project-for-2-years-it-failed/3919166)

### Inferences
- Survivorship bias is heavy: every famous case is a winner, and "made in days" describes the prototype, not the live game.
- Transferable lessons: test the core in 2-6 weeks, look at D1 and session length, then either invest or drop. An idea must be clear from the icon, title and a 5-second clip.
- For a beginner, partnering with someone experienced after early traction is a normal route, not a failure.

### Gaps
- No reliable budget for any hit. No verified developer interview for Steal An Egg, Kick a Lucky Block or Throw Food For Animals. Steal a Brainrot team size not verified.
- The ROLearn "500 to 50K CCU" case study does not name the game in the extract I read and its D1 numbers (18% to 29%) are far above platform norms; treat as unverified and do not use — [link](https://rolearn.dev/case-studies/simulator-500-to-50k/)

## 3. What drives retention (and likes)?

### Takeaway
The first 1-3 minutes decide most of it: Roblox now penalises early exits directly. A realistic target is ~10% D1 retention and ~10+ minute sessions. After that come visible progression, reasons to return (offline progress, timers, dailies), and playing with friends. Likes are not a listed ranking signal; they mainly affect whether people click.

### Cited Findings

**What Roblox ranks (since 15 June 2026)**
- Most important: play-through rate; first-play bounce rate (negative signal, measured under 60 s and 61-180 s); play days per user; playtime per user (capped at 60 min/day). Important: intentional co-play days, qualified sessions, spend days, Robux spent. Windows: Day 1, Days 2-7, Days 8-28 — [Discovery docs](https://create.roblox.com/docs/discovery)
- Only players who arrive from Home recommendations count for ranking; ads, search, friends and social can only help a game get considered — [Discovery docs](https://create.roblox.com/docs/discovery)
- No penalty for a weak start: the window moves, and a fixed game keeps being tested with new users. "If retention is low, focus on core gameplay first" — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- A custom thumbnail is required to get Home impressions — [Discovery docs](https://create.roblox.com/docs/discovery)

**Benchmarks (GameAnalytics)**
- 2026 report, larger established games: median D1 10.3%, D7 1.6%, D30 0.5%; D1 p25 8.4%, p75 12.9%, p90 15.9%, p99 22.2%. Median session per game 9.8 min; p75 12.0; p90 14.7. The realistic climb is "usually won in the first two minutes" — [GameAnalytics 2026](https://www.gameanalytics.com/reports/2026-roblox-report)
- 2025 report, median D1 by session length: 0-3 min 4.3%; 4-6 min 6.2%; 7-12 min 7.9%; 13-18 min 10.2%; 19-24 min 11.5% — [GameAnalytics 2025](https://www.gameanalytics.com/reports/2025-roblox-report)
- Vendor sample (games using its SDK), so not the whole platform.

**First minutes / onboarding**
- Official: avoid long tutorials, get to the fun fast, give a joyful moment after the first loop, preview future progress; track the completion rate of each step and fix the big drops — [Retention docs](https://create.roblox.com/docs/production/analytics/retention), [Onboarding docs](https://create.roblox.com/docs/production/game-design/onboarding)
- Real funnel (236 players, tycoon): 51% never did the first action, 4% finished the tutorial. Fixes: 9 steps cut to 5, explain why at each step, 3 buttons at start instead of 8, confetti plus a reward at the end. After a first round of fixes 77% did the first action — [Reddit, Oct 2026](https://www.reddit.com/r/robloxgamedev/comments/1x4hpkf/my_first_roblox_game_flopped_on_ads_heres_the/)
- Round-based game: about a quarter of new players left before the first round started and another quarter during it; 60-70% never reached round two; D1 3-5% — [Reddit, Nov 2026](https://www.reddit.com/r/RobloxDevelopers/comments/1xq8omr/ants_spent_79_on_roblox_ads_got_99k_plays_but/)
- First-minute rework alone: D1 1.85% to 3.13%, still far below its genre median of ~10% — [Reddit](https://www.reddit.com/r/robloxgamedev/comments/1xs76ow/dev_log_followup_my_d1_went_185_313_after_the/)

**Progression**
- D7 depends on the progression system, D30 on fresh content and social mechanics — [Retention docs](https://create.roblox.com/docs/production/analytics/retention)

**Offline progress, timers, daily rewards**
- Offline/idle progress, time-gated rewards, rotating shops and 3-7 minute micro-goals are called out as re-entry design in top games — [GameAnalytics 2025](https://www.gameanalytics.com/reports/2025-roblox-report)
- Official docs recommend dailies (short tasks, small reliable rewards) and offer a ready-made Engagement Rewards package with login streaks — [Quest design](https://create.roblox.com/docs/production/game-design/introduction-to-quest-design), [Engagement rewards](https://create.roblox.com/docs/resources/feature-packages/engagement-rewards)
- Caution: the failed two-year project also had daily rewards and events, so they do not rescue a weak first session — [DevForum](https://devforum.roblox.com/t/i-worked-on-a-project-for-2-years-it-failed/3919166)

**Social / co-op**
- Official: "single-player games often find it harder to build and retain an audience on Roblox"; players act as evergreen content for each other — [Design for Roblox](http://create.roblox.com/docs/production/game-design/design-for-roblox)
- Intentional co-play = join, invite or private server, not matchmaking — [DevForum, Mar 2025](https://devforum.roblox.com/t/boost-your-discovery-with-the-improved-recommended-for-you-algorithm-and-analytics-for-creators/3587441)

**Updates and events: weaker than folklore says**
- Among games at 2,000+, median share of September level kept in November: daily publishers 60%, weekly 56%, 2-4 times a week 53%. In the three days after a publish the median game was at 0.90 of its prior level vs 0.97 normal drift; 30% of publishes were followed by a 10%+ rise — [ROLearn](https://rolearn.dev/insights/roblox-10k-ccu-milestone-guide)
- New-content events: median lift 7.6% (middle half -9% to +41%) — [same](https://rolearn.dev/insights/roblox-10k-ccu-milestone-guide)
- Official cadence: small updates every 2-4 weeks, bigger features every 2-3 months — [Retention docs](https://create.roblox.com/docs/production/analytics/retention)

**Likes**
- Likes do not appear in the published signal list — [Discovery docs](https://create.roblox.com/docs/discovery); developers note that a low ratio still puts people off clicking (opinion) — [DevForum](https://devforum.roblox.com/t/how-do-favoriteslikes-help-a-game-and-do-dislikes-do-anything/3272665)
- Rewarding players for a like is described on the DevForum as against policy, and scripts cannot check who liked; a neutral request is considered fine (user answers, 2024; verify current rules) — [DevForum](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)
- Reference ratios, Nov-Dec 2026: Throw Food 94%, RIVALS 94%, Steal An Egg 91%, Brookhaven 86% — [Bloxodes](https://bloxodes.com/stats/reports/roblox-november-2026); +1 Speed Keyboard Escape 97% — [BLOXG](https://bloxg.com/games/x100-1-speed-keyboard-escape-candy-chocolate)

### Inferences
- Cheap, high-value checklist for a solo developer: playable in <15 s; first win in <60 s; no lobby wait (bot fallback); one visible number that grows; next goal always on screen; reason to return tomorrow; a friend-invite reason; good performance on weak phones; a polite like request after a win, not on join.
- Likes per visit are low even in hits (+1 Speed: ~10.5M votes on 6.8B visits, about 0.15%), so "many likes" is mostly a function of many visits.
- 85-90% likes is ordinary for a good game; below ~75% signals frustration.

### Gaps
- No controlled public data isolating the effect of daily rewards or offline progress; evidence is correlational or expert opinion.
- No official source found linking like ratio to Home ranking either way beyond its absence from the list.

## 4. Chess/board games and tornado/disaster/speed-training games

### Takeaway
Chess is unexpectedly hot: a cluster of chess games launched Oct-Dec 2026 went from zero to a combined ~35-40K live players, led by RoChess! (~12K average, ~19K peak). Tornado games are a small niche with few winners, tsunami/brainrot escape has collapsed, and "+1 speed" is saturated.

### Cited Findings

**Chess and board games (Dec 2026)**

| Game | Created | Players | Visits | Likes |
|---|---|---|---|---|
| RoChess! (1 Elo Chess) | 31 Oct 2026 (relaunch) | 12.6K 7-day avg; peak 19.4K on 21 Dec | 81.3M | 74% |
| Chess Battle (Forced En Passant) | 9 Nov 2026 | 5.1K 7-day avg (+143% w/w); peak ~11K | 13.8M | 88% |
| Play Chess! (Chess Community) | 30 Oct 2026 | ~4.9K now; peak 6.8K on 5 Dec | 16-17M | 51% |
| Anime Chess (United Chess Community) | 8 Dec 2026 | ~2-3.5K; 13.1 min sessions | 0.57M | 96% |
| Chess Duels | late Oct 2026 | ~2.0K 7-day avg, down 53% over 30 days | 26.8M | 86% |
| Monopoly (GroovyII) | Jan 2026 | 1-3.5K | 43M | 82% |
| Chess Club | ~early 2025 | ~0.75-0.8K | 27M | 73% |
| CHESS! (Cookie development) | Jan 2021 | ~0.5-0.7K | 118M | 72% |

Sources: [Creator Exchange RoChess](https://creatorexchange.io/roblox-game/10773907070/rochess), [Pretrend RoChess](https://pretrend.app/game/rochess-10773907070/), [CCUCheck RoChess](https://ccucheck.com/games/130878180532794), [Creator Exchange Chess Battle](https://creatorexchange.io/roblox-game/10775514530/chess-battle), [BLOXG Chess Battle](https://bloxg.com/games/chess-battle), [RoUtility Play Chess](https://routility.io/games/10773837893), [Bloxodes Anime Chess](https://bloxodes.com/stats/games/anime-chess-10782377923), [Creator Exchange Anime Chess](https://creatorexchange.io/roblox-game/10782377923/anime-chess), [CCUCheck Chess Duels](https://ccucheck.com/games/89083628291452), [RoRizz board games](https://rorizz.com/explore/board-card-games), [Pretrend board games](https://pretrend.app/theme/board-card-games/), [StatRoblox](https://statroblox.com/genres/strategy/board-card-games)

- RoRizz snapshot: RoChess 17.7K + Chess Battle 10K + Play Chess 5.1K + Anime Chess 3.5K + Chess Duels 2.4K playing at the same time — [RoRizz](https://rorizz.com/explore/board-card-games)
- RoChess was found on 31 Oct 2026 at 28 players. An earlier copy (created 1 Oct) had peaked at 12,475 on 25 Oct and was last updated on 27 Oct; the group then republished under a new ID (reason not found) — [CCUCheck](https://ccucheck.com/games/130878180532794), [StatRoblox](https://statroblox.com/games/10768845402/rochess)
- RoChess's average went from 2,440 to 5,140 in the week after its 14 Nov "Tournaments!" update, then 6,790 (timing link, not proven cause) — [Creator Exchange](https://creatorexchange.io/roblox-game/10773907070/rochess)
- What leaders offer: rated online games in several time controls, game review with accuracy scores, 20-30K puzzles, analysis board with engine, bots from beginner to master, named openings, leaderboards, anticheat/moderation, 50-player servers — [RoChess](https://creatorexchange.io/roblox-game/10773907070/rochess), [Play Chess!](https://routility.io/games/10773837893)
- Chess Battle adds Bronze-to-Grandmaster ranks, tournament badges, an explicit "New to chess? Start with a beginner bot" line, and sells Unlimited Lessons and VIP — [FreshGameRadar](https://freshgameradar.com/games/chess-battle/), [Roblox page](https://www.roblox.com/games/99228700827400/Chess-Battle)
- Sessions are short: RoChess ~6.9 min, Chess Battle ~8.6 min, Anime Chess ~13.1 min — [CE](https://creatorexchange.io/roblox-game/10773907070/rochess), [CE](https://creatorexchange.io/roblox-game/10775514530/chess-battle), [CE](https://creatorexchange.io/roblox-game/10782377923/anime-chess)
- GothamChess (Levy Rozman) covered "ROBLOX CHESS" on 18 Dec 2026: 511K views in a little over two hours; the clip was a Roblox-style animation, not gameplay — [Trari](https://trari.com/en/story/gothamchess-74877/)

**Tornado / disaster**
- Natural Disaster Survival (2008): ~9.1K average, record 14.5K on 21 Dec 2026 (tracking since Nov), 91% likes, 4.6B visits. Still the genre leader after 18 years — [PlayTime](https://playtimestats.com/game/natural-disaster-survival)
- Chase a Storm! (9 Nov 2026): crews of 1-4 film tornadoes to meet a money quota; peak 10.7K on 27 Nov; ~1.1K average by 20 Dec; 97% likes; 10.4M visits — [PlayTime](https://playtimestats.com/game/chase-a-storm), [comparison table](https://chaseastorm.org/roblox-storm-chasing-games)
- 30 Nov 2026 snapshot of others: Tornado Lab 973, Twisted 603 (207M visits), Dorothy! 521, TwisterX 244, Helicity 186 — [chaseastorm.org (fan/guide site)](https://chaseastorm.org/roblox-storm-chasing-games)
- Tornado Alley Ultimate: ~45 average; peaked at 3,337 in Nov 2021 — [Creator Exchange](https://creatorexchange.io/roblox-game/806257808/tornado-alley-ultimate), [Rolimon's](https://www.rolimons.com/game/2313058949)
- Escape The Tornado (STOP INC.): 52 average, down 68% over 91 days, 91% likes — [Creator Exchange](https://creatorexchange.io/roblox-game/8846826872/escape-the-tornado)
- Be a Tornado: 17 players on the check date despite 74M visits and 91% likes — [RoUtility](https://routility.io/games/6061729346). Escape TORNADO For Brainrots (Jan 2026): 239 lifetime visits — [BloxBunny](https://bloxbunny.com/games/9606567216/escape-tornado-for-brainrots)
- Solo disaster game after 8 months of work: 4 min new-user sessions; 63% played round 1, 27% round 2, 14% round 3; 40K Robux of ads with no organic lift — [DevForum, Apr 2026](https://devforum.roblox.com/t/disastery-low-retention-and-monetization-looking-for-feedback/4571826)

**Speed training**
- Current leaders: +1 Speed Keyboard For Eggs 13.5K (98% likes, 3 months old), +1 Speed Keyboard Escape ~11-17K, +1 GO! Speed Parkour Escape 2.8K, +1 Speed Swimming 1.7K; format flagged saturated — [Pretrend](https://pretrend.app/theme/plusone)
- A generic "+1 Speed Escape" averages ~23 players — [CCUCheck](https://ccucheck.com/games/103701307876340)
- Speed training also works as a component: Steal An Egg players train speed on a treadmill to steal better — [Roblox page](https://www.roblox.com/games/107778070777162/Steal-An-Egg)

### Inferences
- Winners in chess differ from older boards by being a full chess.com-like service: instant rated matchmaking, bots so nobody waits, puzzles, review, ranks. A plain 1v1 board is now below the market standard.
- Gaps in chess: (a) satisfaction, since the leader has only 74% likes and Play Chess! 51%, while Chess Battle (88%) and Anime Chess (96%, small and new sample) show a friendlier or themed version is liked more; (b) total beginners and kids; (c) spectacle: animated captures, themes, short 1-3 minute modes; (d) play with friends, 2v2/party modes, variants; (e) localisation (not verified as a gap); (f) return reasons such as daily puzzle, streaks, cosmetic piece sets.
- Rated chess needs player liquidity: with few players, matchmaking fails. Bots, friend invites and small lobbies are essential for a new entrant.
- The chess window may close: at least five clones launched in ten weeks, Chess Duels has already halved, and Pretrend reports RoChess is growing no faster than the market (22 Dec) — [Pretrend](https://pretrend.app/game/rochess-10773907070/). Differentiated entry is plausible; an identical clone is not.
- Tornado: visual hook gets clicks and good like ratios (87-97%) but weak long-term play. The co-op job/quota framing (Chase a Storm) reached more than pure "run away". Untested gap: tornado + co-op + persistent base/vehicle progression.
- Speed training is best used as a progression layer inside another idea, not as the title concept.

### Gaps
- What triggered the chess wave (short videos, a creator, or algorithm) was not found; nor team size/background of the chess studios.
- No retention data for chess titles. Tracker revenue estimates are not verified.

## 5. Realistic odds of success

### Takeaway
Most games stay near zero. Even among games that trackers consider active, the median has about 45 players, roughly 1 in 10 of those reach ~800, and most new hits fade within a month. For a beginner's first game, tens to a few hundred concurrent players would already be a good result.

### Cited Findings
- Tracked active games, 1-22 Oct 2026 (15,799 games): median 45 CCU; a quarter below 15; 34.9% at 100+; 8.5% at 1,000+; top 10% starts at 783 — [ROLearn Intelligence](https://intelligence.rolearn.dev/reports/roblox-genre-ccu-benchmarks-2026). Survivorship: games enter tracking only once they attract players.
- In a wider set of 196,760 game records, Nov 2026: 6,707 averaged 100+ (3.4%), 1,895 averaged 1,000+ (~1.0%), 241 averaged 10,000+ (~0.12%), 9 averaged 100,000+ — [ROLearn statistics](https://rolearn.dev/trend-reports/roblox-statistics-2026) (percentages are my arithmetic)
- StatRoblox catalogue of 67,547 games: 2.1% had 1,000+ playing — [StatRoblox](https://statroblox.com/guides/is-making-a-roblox-game-worth-it)
- One week (23-29 Nov 2026): 1.33M universes created, of which 3,266 reached 10+ players that week (~0.25%, my arithmetic; many universes are empty test places that are never meant for players) — [CCUCheck](https://ccucheck.com/reports/genre-index/2026-11-23)
- New games created since 15 Apr 2026, to early Dec: 2,940 reached a 2,000 daily average, 714 reached 10,000, 13 reached 100,000 — [ROLearn](https://rolearn.dev/guidance/scaling-1k-to-100k)
- Of the 714: median 26 days from creation to 10K; 89% made it within 60 days; the median stayed at 10K+ only 6 days; those peaking at 10K+ kept a median 61% of peak after 7 days, 34% after 14 and 8% after 30; 153 still averaged 10K+ in November — [ROLearn](https://rolearn.dev/insights/roblox-10k-ccu-milestone-guide)
- Of 846 games averaging 2,000+ in May 2026, 280 still did in November; the median was at 22% of its May level — [same](https://rolearn.dev/insights/roblox-10k-ccu-milestone-guide)
- Mid-sized success is becoming more common: games at 10K+ rose from 130 (May) to 241 (Nov) while 100K+ fell from 13 to 9 — [same](https://rolearn.dev/insights/roblox-10k-ccu-milestone-guide)
- Money: ~$1.7B DevEx in the 12 months to June 2026 across 42,000+ accounts; median ~$1,500/year; top 1,000 took 82% (tier totals derived from Roblox figures) — [Vector1](https://vector1.ai/f/roblox-creator-economy-payout-concentration). Most creators never cash out at all, so even that median is a selected group.
- Third-party model: a simulator averaging 100 players earns roughly $469/month, one with 1,000 about $4,692 — [StatRoblox](https://statroblox.com/guides/is-making-a-roblox-game-worth-it) (estimate; other models differ)

### Inferences
- Several small, quick attempts beat one long project: success shows early (weeks), and failure is the usual outcome.
- Suggested staged goals for a beginner: (1) D1 5%+ and 7+ min sessions; (2) D1 ~10% and 10+ min; (3) 50-100 stable CCU; only then ads, creators and larger content.
- If a game is not moving after about two months of real iteration, change the concept, not just the content (ROLearn's own judgement is similar).

### Gaps
- No official count of games by CCU tier. No dataset for first-time solo developers specifically, so personal odds cannot be stated as a number.
