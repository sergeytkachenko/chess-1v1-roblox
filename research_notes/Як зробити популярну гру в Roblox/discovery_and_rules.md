# Roblox discovery system and the rules limiting a new game's reach (state as of 22 December 2026)

Evidence tags: **[OFFICIAL]** = Roblox docs, staff or filings. **[MEASURED]** = third-party dataset. **[FOLKLORE]** = creator or forum claim, unverified. **[OUTDATED]** = superseded.

## Which signals does Roblox officially say drive Home and Search, and what role do likes play?

### Takeaway
Since 15 June 2026, Home's "Recommended for You" (RFY) is driven mainly by play-through rate, first-play bounce rate, play days and playtime. Co-play, qualified sessions and spend rank second. Likes are on none of Roblox's published signal lists for Home or Search. Search is text match first, then popularity.

### Cited Findings

**Home (RFY)**
- [OFFICIAL, docs updated 18 Dec 2026] "Most important" signals: play-through rate (PTR); first play bounce rate (a negative signal, split into under 60 s and 61-180 s); play days per user; playtime per user (capped at 60 min per user, per game, per day). "Important" signals: intentional co-play days (via join, invite or private server), qualified play sessions, spend days, Robux spent per user — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] Play days and playtime are measured over Day 1, Day 2-7 and Day 8-28 — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL, 15 Jun 2026] Roblox extended the window from 7 to 28 days, removed qualified play-through rate (QPTR), and added PTR and first play bounce rate — [DevForum announcement](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)
- [OUTDATED] The March 2025 list (QPTR plus 7-day signals) still circulates in guides — [DevForum, 31 Mar 2025](https://devforum.roblox.com/t/boost-your-discovery-with-the-improved-recommended-for-you-algorithm-and-analytics-for-creators/3587441)
- [OFFICIAL] Stated reason: overvaluing short-term engagement favoured games that "win attention with exciting thumbnails but don't deliver long-term value" — [Roblox newsroom, 15 Jun 2026](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)
- [OFFICIAL] Two stages. In retrieval, plays from any source (ads, search, friends, social) can get a game considered. In ranking, only the behaviour of users who came organically from RFY counts; users first acquired from ads, friends, search or social are excluded — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] Signals are per-user averages, not totals, so small games with engaged users are "not disadvantaged" — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] Genre and gameplay type are not explicit ranking factors, but inaccurate tags or descriptions cause bounces, which hurt signals. Finite games are not penalised simply for low Day 8-28 retention — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL] Games strong in only retention or only monetization still get impressions; games strong in both may get broader distribution. Advice: fix retention first, then monetization — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL] Roblox's EU-facing transparency article lists the inputs per player: their activity, popularity and trends, language and region, games their friends play, and the game's genre, tags and description. Popularity matters more for new accounts. Age and content settings are applied before any ranking — [Roblox Support](https://en.help.roblox.com/hc/en-us/articles/21416941036564-Recommendations-and-Ranking-on-Roblox)
- [OFFICIAL, in force since 19 Oct 2026] **Hard gate:** games with only a default thumbnail get no homepage recommendation impressions. At least one custom thumbnail is required — [DevForum](https://devforum.roblox.com/t/homepage-recommendation-eligibility-now-requires-a-custom-thumbnail/4945086)

**Search**
- [OFFICIAL] The most important factor is how closely the typed words match a game's name, description and tags. Among equal matches, more popular and trending games come first. Language, region and past activity refine results — [Roblox Support](https://en.help.roblox.com/hc/en-us/articles/21416941036564-Recommendations-and-Ranking-on-Roblox)
- [OFFICIAL] Semantic search works in all officially supported languages for natural queries such as "food games" — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL, 16 Mar 2026] Search results show the game's first 16:9 thumbnail instead of the square icon — [DevForum](https://devforum.roblox.com/t/search-results-will-now-show-169-thumbnails/4525356)
- [OFFICIAL, Jun 2023] Putting the query in double quotes returns only games with those words in the title — [DevForum](https://devforum.roblox.com/t/introducing-exact-match-search-for-experiences/2425969)

**Charts**
- [OFFICIAL] Lists such as Trending and Most Popular rank by popularity across Roblox and are in the same order for everyone — [Roblox Support](https://en.help.roblox.com/hc/en-us/articles/21416941036564-Recommendations-and-Ranking-on-Roblox)
- Secondary source quoting Roblox posts: charts apply safety filters and daily-active-user thresholds (May 2024); "Top Playing Now" ranks by concurrent users (Mar 2025); criteria for the other charts are not published — [rolearn.dev](https://rolearn.dev/insights/roblox-game-discovery-algorithm-2026/)

**Likes**
- [OFFICIAL] Likes, dislikes, favourites and ratings do not appear in the RFY signal list — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md) — nor in the listed inputs for game search or game recommendations — [Roblox Support](https://en.help.roblox.com/hc/en-us/articles/21416941036564-Recommendations-and-Ranking-on-Roblox)
- [OFFICIAL, Aug 2025] Ratings are shown to players as a subtitle under games on Home and on all game detail pages. Roblox announced tests replacing the Home rating with genre or labels such as "Top Trending" for some games — [DevForum](https://devforum.roblox.com/t/upcoming-tests-improving-game-discovery-with-relevant-information/3907203)
- [OFFICIAL] Roblox screens ratings, aiming to show only votes from real users who have visited the game — [Rating Integrity](https://en.help.roblox.com/hc/en-us/articles/7235818866964-Roblox-Rating-Integrity)

### Inferences
- Likes are most plausibly an indirect lever: a visible rating may affect whether people click (PTR). "More likes = higher ranking" is not supported by any official text found.
- The first 60 s and first 3 min are now directly measured. Slow loading, a confusing lobby or waiting for an opponent would count against a game with few players online.
- Co-play counts only when friends join intentionally (join, invite, private server). Two strangers matched together do not generate it.
- A title in one language mainly wins text matches in that language; localised name and description should widen Search reach.

### Gaps
- Roblox publishes priority tiers, not numeric weights.
- No Roblox sentence was found saying outright "likes do not affect ranking"; the conclusion rests on their absence from the published lists.

## What benchmarks exist for D1/D7 retention, session length, click-through and like ratio?

### Takeaway
Roblox publishes no universal targets; it shows each game a private 50th-90th percentile range. The best public data (games over 1M monthly users) has a median D1 of 10.3%, D7 about 1.5% and 9.8-minute sessions. A small game reaching D1 of 10%+ and sessions of 10+ minutes is therefore already at the level of large games.

### Cited Findings
- [MEASURED] 538 Roblox games over 1M monthly users, Aug 2025-Jul 2026 — [GameAnalytics Benchmarks Hub](http://www.gameanalytics.com/benchmarks-hub):

| Metric | P25 | Median | P75 | P90 | P95 |
|---|---|---|---|---|---|
| D1 retention | 8.4% | 10.3% | 12.9% | 15.9% | 18.0% |
| D7 retention | 1.0% | 1.5% | 2.5% | 3.9% | 5.3% |
| D30 retention | 0.3% | 0.5% | 0.9% | 2.0% | 3.0% |
| Session length (min) | 7.3 | 9.8 | 12.0 | 14.7 | 16.6 |
| Sessions per day | 1.34 | 1.56 | 2.07 | 3.22 | 4.06 |

- GameAnalytics' report gives median D7 as 1.6% (the hub says 1.5%) and P99 of 22.2% D1 and 9.1% D7 — [2026 Roblox report](https://www.gameanalytics.com/reports/2026-roblox-report)
- [MEASURED, 2025 edition] Session length works as a "maturity ladder": 0-6 min games are fragile (D1 under 10%), 7-18 min hold attention but not frequency, 19+ min are hits — [GameAnalytics 2025 report](http://www.gameanalytics.com/reports/2025-roblox-report)
- [OFFICIAL, an illustrative example, not a target] Docs show a D1 benchmark range of 12.11% (50th percentile) to 18.73% (90th) — [Analytics dashboard docs](https://create.roblox.com/docs/production/analytics/analytics-dashboard)
- [OFFICIAL] Dashboard benchmarks cover retention, average session time, monetization and play-through rate, compared against games with at least 100 daily active users — [Analytics dashboard docs](https://create.roblox.com/docs/production/analytics/analytics-dashboard)
- [OFFICIAL] Benchmarks do not affect the algorithm "in any way" — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] Look first at D1 retention and average session time — [Analytics docs](https://create.roblox.com/docs/production/analytics)
- Example only: two games on the Up-and-Coming chart when captured had 93% and 87% ratings — [Roblox charts](https://www.roblox.com/charts/up-and-coming)
- [OFFICIAL] In testing, thumbnail personalization (2+ active thumbnails) raised qualified play-through rate by 8.5% on average, and by 50% for some games — [Thumbnails docs](https://create.roblox.com/docs/en-us/production/publishing/thumbnails.md)

### Inferences
- GameAnalytics covers only very large games, so its median is a demanding bar for a new game, not a pass mark.
- With tens of players, retention percentages are noise: at 20 new players, one person changes D1 by 5 points.

### Gaps
- No official or credible public benchmark was found for a "good" PTR or like ratio. Figures quoted in guides should be treated as folklore. The place to look is the game's own Acquisition > Home Recommendations tab.

## How do new games get first impressions, and how long does search indexing take?

### Takeaway
A few plays from any source make a game a candidate for Home; Roblox then tests it on small groups of users daily. There is no published minimum and no guaranteed impressions, so the creator must bring the first players. Search indexing has no official deadline; creators typically report 2-3 days, sometimes 1-2 weeks.

### Cited Findings
- [OFFICIAL] Retrieval needs "only a very low minimum number of plays from any source". Ranking then tests the game with a small set of users, daily, and raises impressions if performance improves — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL, Q&A video, Jun 2026] Staff list valid first sources: ads, Discord, TikTok, YouTube, and links sent to friends and family by message — [Q&A transcript](https://create.roblox.com/docs/videos/recommended-for-you-algorithm-q-a.md)
- [OFFICIAL] New games need not wait 28 days: PTR and bounce are used at once, then Day 1, Day 2-7, Day 8-28 — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL] No penalty for a weak start: signals use a moving window, so a fixed game keeps being retested. Old games can start growing again — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL] About 100 games are shown on each user's Home, chosen from millions — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [OFFICIAL] Ads do not penalise RFY, but ad-acquired users never feed RFY ranking signals and generally won't later see the game in RFY — [Discovery FAQ](https://create.roblox.com/docs/discovery-faq)
- [Creator report, Aug 2026] One new game had 0 Home impressions after about 9 days, with a few plays from Friends and Search; the two strangers who found it had typed its exact name — [DevForum thread](https://devforum.roblox.com/t/new-public-experience-has-received-0-home-recommendation-impressions-after-9-days-is-this-normal/4780294)
- [FOLKLORE] Replies there conflict: one says 50-100 concurrent players and some weeks are needed, another says a steady 3-5+ players a day can suffice — [same thread](https://devforum.roblox.com/t/new-public-experience-has-received-0-home-recommendation-impressions-after-9-days-is-this-normal/4780294). The first contradicts Roblox's "very low minimum".
- Search timing [creator reports]: "2-3 days max" normally, but one game was still missing on day 5; Roblox staff acknowledged similar search issues and said an improvement was planned for later in 2025 — [DevForum, Sep 2025](https://devforum.roblox.com/t/cant-find-experience-normally-takes-3-days-max/3936433). Another user claims 2 weeks on average — [DevForum, Dec 2024](https://devforum.roblox.com/t/why-my-roblox-game-does-not-appear-in-the-roblox-search-engine/3295269)
- [OFFICIAL staff reply, Feb 2025] "Slow search ranking adaptation" was the main reason a popular game was missing from results for its own name — [DevForum](https://devforum.roblox.com/t/major-discovery-issue-with-roblox-search-again/3505804)
- [Creator workaround, Oct 2026] A game missing from profile and search appeared after switching Audience to Private, saving, then back to Public — [DevForum](https://devforum.roblox.com/t/game-does-not-show-up-on-profile-or-search-results/4904242)
- [OFFICIAL] Renaming too often reduces the chance of being found; repeating words or phrases may get a game demoted — [Publishing docs](https://create.roblox.com/docs/en-us/production/publishing/publish-games-and-places.md)

### Inferences
- External players only open the door. Home scale-up depends on strangers from RFY, so fix the first three minutes before promoting heavily.
- Quick visibility test: search the exact title in double quotes, from a 16+ age-checked account.

### Gaps
- Roblox does not publish the minimum number of plays, the size of the test audience or an indexing time.

## What are the current maturity, age-check and publishing rules, and how does a creator lift the 16+ limit?

### Takeaway
"Content May Vary" / 16+ is the normal default for a new game whose creator answered only the single short question; it is not a penalty. It hides the game by default from everyone under 16 and everyone not age-checked. Lifting it takes the full questionnaire, a verified account with 2-step verification, 1,000 Robux (refundable) or a 2-month subscription, and 100 "highly engaged" players within 60 days.

### Cited Findings

**What the label means**
- [OFFICIAL, announced 12 Oct 2026] Answering one question (no age-restricted content) publishes the game to 16+ with a "Content May Vary" label. The full questionnaire (up to 30 questions) can be done any time — [DevForum](https://devforum.roblox.com/t/a-simpler-path-to-publish-plus-invite-early-testers/4930524)
- [OFFICIAL] Only age-checked users 16+ can play. Under-16s need a parent to allow that specific game; under-9s cannot play at all — [Safety FAQs](http://about.roblox.com/safety-faqs)
- [OFFICIAL] These games are unavailable in regions that require the full questionnaire, and cannot run in-game ads — [How to Publish](https://en.help.roblox.com/hc/en-us/articles/203313890-How-to-Publish-Public-Experiences-on-Roblox)

**How many players that excludes**
- [OFFICIAL, 7 days to 30 Sep 2026] 64% of daily users had completed an age check. Of those, 34% were under 13, 37% were 13-17 and 29% were 18+ — [Q3 2026 shareholder letter, SEC](https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm)
- [OFFICIAL] Accounts not age-checked default to Kids (declared 5-8) or Select (declared 9+), whatever age they claim — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)
- [Critical third party] Bleecker Street Research argues the 16+ limit since mid-June 2026 has hurt discovery of new games. It frames its work as a bear case on Roblox stock, so treat as interested — [Bleecker Street](https://www.bleeckerstreetresearch.com/research/rblx)

**Requirements by audience** — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)

| Requirement | 16+ and Trusted Friends | All ages (Kids 5-8, Select 9-15) |
|---|---|---|
| Account | Good standing, at least 2 days old | Good standing |
| Identity | Age check (face or ID) | Under 18: facial age estimation. 18+: government ID |
| 2-step verification | No | Yes |
| Cost | Free | 1,000 Robux refundable per game, or Roblox Plus/Premium active 2 consecutive months |
| Questionnaire | One question | Full |
| Rating | Any except Restricted | Kids: Minimal/Mild. Select: up to Moderate |
| Evaluation | No | Yes: 100 highly engaged players in 60 days, plus safety review |

- [OFFICIAL] Fee amount of 1,000 Robux per game — [Publishing docs](https://create.roblox.com/docs/en-us/production/publishing/publish-games-and-places.md). It is refunded automatically 90 days after the game becomes eligible, or 90 days after payment if it never does; it is lost only if the game is permanently removed for violations — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)
- [OFFICIAL] A lapsed subscription does not unpublish the game; it matters only when publishing or updating for all ages — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)
- [OFFICIAL] "Highly engaged player" = account tenure + playtime in your game + a minimum purchase *anywhere* on Roblox in the last 60 days. They need not spend in your game. Exact cut-offs are not disclosed — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)
- [OFFICIAL] Shortcut: expedited review for 50,000 Robux, refundable, which replaces the 100-player requirement but not the safety standards — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select). Refund can be requested after 90 days; keeping eligibility after withdrawal needs 25 highly engaged players — [Publishing docs](https://create.roblox.com/docs/en-us/production/publishing/publish-games-and-places.md)
- [OFFICIAL] By default the Kids and Select catalogs exclude games with sensitive issues, social hangouts and free-form drawing — [Roblox IR, 16 Jun 2026](https://ir.roblox.com/news/news-details/2026/Roblox-Kids-and-Roblox-Select-Accounts-Now-Available-Worldwide/default.aspx)

**Steps to lift the limit**
1. Check the account at [publishing eligibility settings](https://create.roblox.com/settings/eligibility/publishing-permissions), linked from the [April announcement](https://devforum.roblox.com/t/new-publishing-requirements-evaluation-process-for-games/4573166).
2. Complete verification and turn on 2-step verification.
3. Complete the full Content Ratings Questionnaire honestly. Repeated inaccurate ratings can bring moderation against the game or account — [Content ratings docs](https://create.roblox.com/docs/en-us/production/promotion/content-ratings.md)
4. Pay 1,000 Robux or hold the subscription for 2 months.
5. Track the count in Creator Hub > game > Publish Settings > Manage Audience (evaluated hourly) — [Kids and Select docs](https://create.roblox.com/docs/production/publishing/kids-and-select)
6. When eligible, review the IARC (international age rating) ratings that Roblox reviewers assign — [Content ratings docs](https://create.roblox.com/docs/en-us/production/promotion/content-ratings.md)

**Timeline (older guides are wrong on the numbers)**
- 13 Apr 2026: new requirements announced, effective 19 May; ID, 2-step verification and a subscription were needed for all ages — [DevForum](https://devforum.roblox.com/t/new-publishing-requirements-evaluation-process-for-games/4573166)
- 11 May 2026: 1,000 Robux fee added as an alternative to the subscription — [same post](https://devforum.roblox.com/t/new-publishing-requirements-evaluation-process-for-games/4573166)
- 16 Jun 2026: Kids and Select launched globally — [Roblox newsroom](https://about.roblox.com/newsroom/2026/06/age-based-roblox-kids-and-select-accounts-now-globally-available)
- 6 Jul: definition of highly engaged player relaxed. 16 Jul: maintenance bar 100 → 25. 19 Aug: entry bar 500 → 250 [OUTDATED] — [DevForum](https://devforum.roblox.com/t/highly-engaged-player-threshold-drops-to-250/4820164)
- **19 Nov 2026: entry bar starts dropping from 250 to 100 (current)** — [DevForum](https://devforum.roblox.com/t/a-simpler-path-to-publish-plus-invite-early-testers/4930524)
- Upcoming: Kids/Select games without IARC ratings may be removed from that catalog in Australia. Docs versions differ on the date: 26 Jan 2027 — [docs, .md copy](https://create.roblox.com/docs/en-us/production/promotion/content-ratings.md) — or 2 Feb 2027 — [docs, web copy](https://create.roblox.com/docs/production/promotion/content-ratings)

**Other access points**
- [OFFICIAL] Up to 10 similar-aged friends can be invited as early testers before release — [Publishing docs](https://create.roblox.com/docs/en-us/production/publishing/publish-games-and-places.md)
- [OFFICIAL] Roblox was restored in Russia in June 2026 — [Roblox newsroom, 11 Jun 2026](https://about.roblox.com/en-au/newsroom/2026/06/roblox-access-restored-in-russia) — after a block dating from 3 Dec 2025 — [vpnAlert](https://vpnalert.com/tools/censorship-monitor/russia/roblox/). Relevant to any Russian-language game.

### Inferences
- If only 64% of daily users are age-checked and 29% of those are 18+, checked adults are about 19% of daily users (0.64 × 0.29). Adding 16-17-year-olds, whose share is unpublished, the 16+ audience is plausibly a quarter to a third of daily users. This is an estimate, not a Roblox figure.
- A plain board game with no violence, gambling or free-form social features should plausibly rate Minimal, making it eligible for all tiers. The questionnaire decides.
- Completing the questionnaire alone does not remove the 16+ limit; the 100-player evaluation is the real bottleneck, and those players must be 16+ and recent spenders.

### Gaps
- Exact account-age, playtime and spend cut-offs for a "highly engaged player" are undisclosed.
- The list of regions where "Content May Vary" games are blocked was not found.
- Roblox said the drop to 100 would "begin" on 19 Nov; the docs now state 100, but the creator should confirm the number in their own dashboard.

## What are the rules on titles, icons, thumbnails, misleading metadata and fake engagement?

### Takeaway
Metadata must be accurate, original and suitable for all ages; giveaways, mismatches and clones lose reach. Bought bot engagement is excluded from Home ranking and bot votes are rolled back. Asking for likes is fine; giving rewards in exchange for them conflicts with Roblox's promo rules.

### Cited Findings

**Titles, icons, thumbnails**
- [OFFICIAL] Reduced exposure applies to: metadata implying monetary rewards ("Robux! Play now!"), metadata that doesn't match the gameplay, and games closely resembling existing ones — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] The Creator Dashboard shows a banner, updated daily, if a game's exposure is reduced. Status is reassessed with each update — [Discovery docs](https://create.roblox.com/docs/en-us/discovery.md)
- [OFFICIAL] Community Standards ban "deceptive, sensational, duplicative, or otherwise misleading content or metadata" used to drive discoverability or engagement — [Community Standards](https://about.roblox.com/community-standards)
- [OFFICIAL] "Roblox", "Blox" and similar names are not allowed in titles of games created since 22 June 2022 — [Name and Logo guidelines](https://en.help.roblox.com/hc/en-us/articles/115001708126-Roblox-Name-and-Logo)
- [OFFICIAL] Images must suit a broad audience: no heavy blood, firearms aimed at the viewer, horrifying characters, toilets or casino games in use. Avoid key text at the bottom, where the player count can cover it — [Thumbnails docs](https://create.roblox.com/docs/production/publishing/thumbnails)
- [OFFICIAL] Format: 16:9, ideally 1920×1080; homepage thumbnails under 3 MB. 2-5 active thumbnails switch on personalization — [Thumbnails docs](https://create.roblox.com/docs/en-us/production/publishing/thumbnails.md)

**Fake engagement**
- [OFFICIAL, 19 Aug 2026] Bots violate the Community Standards and Terms. "We exclude all known bot engagement from Recommended For You". Votes, follows and group joins from removed bots are rolled back, and bots may be kicked mid-session — [DevForum](https://devforum.roblox.com/t/actioning-against-bot-accounts-on-roblox/4820656)
- [OFFICIAL, 23 Nov 2026] "Don't buy followers. Buying and selling follows is against our policies, and paid follows are being removed" — [same post](https://devforum.roblox.com/t/actioning-against-bot-accounts-on-roblox/4820656)

**Rewarding likes**
- [OFFICIAL, current] In-game promo rewards are allowed only if "there is no exchange or transaction necessary", the reward has no Robux or real-money value, is usable only in that game, and redemption details are public — [Promo Offers policy](https://en.help.roblox.com/hc/en-us/articles/10549651908244-Promo-Offers-for-Virtual-Rewards)
- [OUTDATED wording, 2019] An earlier version of the rules was explicit: promo codes were fine "only so long as they are not in exchange for something (e.g., in exchange for a thumb up on your game)" — quoted on [DevForum, Jan 2019](https://devforum.roblox.com/t/rewards-through-likingfavoritinginvites/233704)
- [Creator consensus] A game cannot detect whether a player liked it, so "like for a reward" is also a false promise. Asking politely is fine — [DevForum, Apr 2024](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)
- [OFFICIAL] Users may not independently run contests or games of chance with Robux or real-money prizes — [Community Standards](https://about.roblox.com/community-standards)

### Inferences
- Safest wording: "Enjoying the game? Leave a like", shown after a good moment (a win, a finished match), with no reward attached.
- Public codes released at like milestones ("new code at 100 likes") are a grey zone: no individual exchange, but still an incentive. Forum opinion tolerates it; no explicit current official ruling was found.
- Bought likes or players would not help Home ranking and would not count as "highly engaged players", since that metric is built to filter fakes.

### Gaps
- No current official sentence was found naming *purchased likes* specifically (follows are named explicitly; bot votes are covered through rollback).
- Specific penalties for a creator who buys engagement are not published in the sources read.
