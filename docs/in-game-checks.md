# In-game checks

The specs run against a fake WoW API. These are the things only a real WoW Forever client can confirm. Do them once after installing (`docs/install.md`), ideally with two guildies online, one of them an officer. Write down anything that differs.

## Unverified facts (`C.UNVERIFIED` in Constants.lua)

### TRADESKILL_API
Which profession API Forever has. The addon tries, in order: retail `C_TradeSkillUI` (on `TRADE_SKILL_SHOW` / `TRADE_SKILL_LIST_UPDATE`), classic `GetTradeSkillInfo`, and for Enchanting the classic `GetCraftInfo` (`CRAFT_SHOW`).
Check: open each profession window. Chat should say "Shared your N <profession> recipes with the guild." and the Crafters tab should list them. If nothing is said for a profession, tell the maintainer which one; that API needs work.

### INVITE_API
Check: post a run, have a guildie press *Ask spot*, then press *Invite* in My runs. The party invite should arrive. If you get an error or a "blocked action" message instead, it is the invite call.

### GUILD_JOIN_MSG
Check: as an officer, tick "Send the welcome whisper" in the Guild tab, then invite someone to the guild. They should get the whisper from exactly one officer within about 4 seconds.

### CHAT_GUILD
Check: "Post + announce in /g" puts one line in guild chat. A second press within 5 minutes is refused with "You can announce again in N s".

## First session

1. `/ekr` opens the window, and so does the minimap coin. Escape, X, or `/ekr` again close it. `/ekr help` lists the commands.
2. The top line shows `<EUROKREM>`, the number online and "N running the addon".
3. Boosts: post a run. A guildie with the addon sees it within a few seconds. They press *Ask spot*, and you get a chat line plus a count on the Boosts tab button. Use `-`/`+` in My runs to set taken spots; the run shows "full" for others when all spots are taken.
4. Helpers: tick a role and press "I'm available for an hour". Another guildie asks for help with that topic, and you get a chat line with a sound.
5. Events: create one, sign up as each role, withdraw. Others see the counts.
6. Guild tab (officer): change the price cap, then Save and share. A non-officer sees the new cap, and posting a run above it is refused.
7. Sync after being offline: log out a character, have someone post a run, log back in. Within about 10 seconds the run should be there.
8. Version banner: if one player runs a build with a higher `## Version` than the other, the older one sees the blue banner and a chat line.
9. `/reload` keeps everything that has not expired.

## Comfort checks (0.5.0)

1. Guild > My settings > Text size: Normal, Large and Huge change every text in the window at once, and nothing gets cut off vertically in Huge.
2. Drag the grip in the bottom-right corner: the whole window grows and shrinks (80% to 140%). Move the window, `/reload`: it opens where you left it. Reset position brings it back to the middle.
3. Boosts > Offer a run > Dungeon: a list opens, with your level's dungeons on top. The mouse wheel scrolls it, and clicking outside or picking closes it.
4. Remove on your own run: the button turns red and says "Sure?". Wait 3 seconds and it goes back to Remove. Click twice and the run goes, and Undo appears at the bottom right for 10 seconds. A guildie should still see the run until the 10 seconds are up.
5. Key Bindings > AddOns > EUROKREM: bind a key, and it opens and closes the window.
6. In the run form, Tab moves to the next box and Enter posts.

## Calendar checks (0.6.0)

1. Events > Calendar: seven columns Mon to Sun, four rows. Today has a gold line on top and a gold date; earlier days this week are greyed.
2. Create an event three weeks out: it appears on that day as "20:30 Name". A guildie with the addon sees it on the same day (in their own clock).
3. Click that day: the event opens on the right. With two events on one day, a second click moves to the other one.
4. Click an empty day from today on: the New event form opens with that day in the Day list. Clicking a greyed day says "That day is over".
5. Huge text size: day numbers and event lines are not cut off vertically, and the bottom line (the date range) stays inside the panel.
6. `/reload`: the Events tab opens in the view you last used.

## Not done in this build

- Reagent lists for recipes (only names are shared, to keep messages small).
