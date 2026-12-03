# Changelog

## 0.6.0 (2026-12-03)

Events calendar.

- **Calendar view** on the Events tab: switch between List and Calendar at the top left. The calendar shows this week and the next three, Monday first, with today marked in gold and each event's time and name on its day. Hover a day to see all its events and how many signed up.
- **Click a day** to open its event on the right. Click again to move to the next event that day. Click an empty day to plan an event on it: the form opens with that day already picked.
- **Plan further ahead**: events can be set up to four weeks out (it was one week). Boost runs still take a day within the week.
- The Events tab remembers whether you last used List or Calendar.

## 0.5.0 (2026-12-03)

Easier to read and use (the ergonomic pass in docs/mockup/ergonomics.html).

- **Text size**: Normal, Large (new default) or Huge, in Guild > My settings. The window can be made bigger or smaller (drag the corner grip, or -/+), and it remembers where you put it.
- **Dungeon list**: pick the dungeon from a list, with the ones that fit your level on top, instead of clicking through 23. Runs and events can start on any day and time.
- **Remove asks "Sure?"** first, and Undo stays up for 10 seconds. The guild only hears about a removal once the 10 seconds are up.
- **My runs (2)** glows when someone asks for a spot, and the Boosts tab opens on it.
- **Sign up in one click**: Tank, Healer or DPS buttons. Your class's usual role is highlighted, and your last pick is remembered. Tentative is a toggle.
- **Keyboard**: Tab and Shift+Tab move between boxes, Enter posts the form. There's a key binding to open the window (Key Bindings > AddOns > EUROKREM).
- **Tooltips** on cycle buttons and dropdowns. Hover a run, a request, a recipe or a recruit to see the full text.
- **Errors appear next to the button** you pressed, as well as in the status line.

## 0.4.0 (2026-12-03)

New look.

- Dark leather-and-iron background behind the whole window, with panels that let it show through.
- A spiked iron header plate with red cloth at the top of the window, the EUROKREM logo on it.
- Illustrations on empty tabs: a bored orc on a chest (no runs yet), a troll with a lantern (no helpers), a goblin at his anvil (no recipes), a tauren on a war drum (no events), and a skeleton waving the guild banner (no players on your recruit list).

## 0.3.0 (2026-12-03)

Recruiting.

- New Recruit tab: the recruitment ad with long and short versions, a character count, a channel picker and a Post button limited to once every 15 minutes.
- The Discord invite in a copy box. Officers set the link in the Guild tab, and it syncs like the other guild info.
- Players you met: add your target, whisper them the recruit text, track new / whispered / invited / joined / declined, and copy the ready /ginvite line. The game only accepts guild invites typed or from its own menus.

## 0.2.0 (2026-12-02)

Horde edition.

- Window in Horde colours: blood red edges and buttons, iron-dark panels, gold text. The update banner is amber.
- The EUROKREM logo in the title bar, and the EK crest on the minimap button and in the AddOns list.
- The Stockade is removed from the boost dungeon list (it is inside Stormwind).

## 0.1.0 (2026-12-02)

First build.

- Boosts: post runs with dungeon, levels, spots, guild price and start time; ask for a spot; invite askers from My runs; boost requests; /g announcement limited to once per 5 minutes; officers set a price cap.
- Helpers: roles, "available for an hour", help requests that ping matching helpers.
- Crafters: recipes shared when a profession window opens; search by recipe and profession.
- Events: create events, sign up as Tank / Healer / DPS or tentative, withdraw.
- Guild: MOTD, rules, welcome whisper (sent by one officer per new member), price cap, members with their addon version.
- Sync over the guild addon channel with catch-up on login; update banner when a newer version is seen.
- Minimap button, `/ekr` slash command.
