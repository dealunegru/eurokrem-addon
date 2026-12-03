local _, ns = ...

-- Fixed values, and the facts nobody has confirmed in a WoW Forever client yet.
-- Each C.UNVERIFIED key has a section in docs/in-game-checks.md.
ns.C = {
  ADDON_TITLE = "EUROKREM",
  COMM_PREFIX = "EUROKREM", -- 16 characters at most
  DB_VERSION = 1,
  DAY = 86400,
  HOUR = 3600,

  ROSTER_THROTTLE = 10, -- seconds between roster requests (the client ignores closer calls)
  OFFICER_RANK = 1, -- rank index at or below which a member counts as an officer (0 = guild master)
  MAX_TEXT = 120, -- longest free text kept in a record
  MAX_RECIPES = 600,
  MAX_PRICE = 1000, -- gold; the guild cap is set lower in the Guild tab
  DEFAULT_PRICE_CAP = 20,
  ANNOUNCE_COOLDOWN = 300, -- seconds between /g announcements of one booster
  HELLO_DELAY = 6, -- seconds after login before asking the guild what we missed
  REPLY_DELAY_MIN = 1, -- a reply to a hello waits a random 1..4 s so only one guildie answers
  REPLY_DELAY_MAX = 4,
  PRUNE_EVERY = 60,

  -- Recruiting (Recruit tab)
  AD_COOLDOWN = 900, -- 15 minutes between ads, so nobody gets reported for spam
  DEFAULT_DISCORD = "discord.gg/S5UYrKhmNc",
  DEFAULT_AD = "<EUROKREM> (Horde) is rising again! Old guild from vanilla & TBC, now rebuilding from scratch: "
    .. "Discord, own guild addon, events. Relaxed, real life first. New players very welcome. Old EUROKREM members: come home! /w me",
  SHORT_AD = "<EUROKREM> (Horde) is rebuilding! Vanilla/TBC guild back from the dead. Newbies welcome, relaxed, no drama. "
    .. "Remember EUROKREM? Come home! /w me for an invite",
  RECRUIT_WHISPER = "Hey! We're putting together a new guild, <EUROKREM>, and you played really well, so we'd love to have "
    .. "you with us. Dungeons, raids, boosts, crafters and a Discord. Want an invite?",
  -- Chat channels the ad can go to: number as /chatlist shows it in a capital city, and a label.
  AD_CHANNELS = { { 2, "Trade (2)" }, { 4, "LookingForGroup (4)" }, { 1, "General (1)" } },

  -- Comfort (0.5.0): text size, window scale, safe removing
  TEXT_SIZES = { Normal = 11, Large = 13, Huge = 15 }, -- point sizes of the window's body text
  TEXT_SIZE_ORDER = { "Normal", "Large", "Huge" },
  DEFAULT_TEXT_SIZE = "Large",
  SCALE_MIN = 0.8,
  SCALE_MAX = 1.4,
  CONFIRM_SECONDS = 3, -- a Remove button stays on "Sure?" this long
  UNDO_SECONDS = 10, -- a removal is shared with the guild only after this, so Undo is local
  FLASH_SECONDS = 4, -- the error bubble next to a button
  -- Event role suggested by class (the player can pick another; the last pick is remembered)
  CLASS_ROLE = { WARRIOR = "Tank", PALADIN = "Healer", PRIEST = "Healer", SHAMAN = "Healer", DRUID = "Healer" },

  -- How long each kind of record lives (seconds after it is made, or after its start time).
  TTL = {
    offer = 3 * 3600, -- after the run's start
    ask = 3 * 3600,
    request = 24 * 3600,
    avail = 3600,
    help = 2 * 3600,
    craft = 60 * 86400,
    event = 6 * 3600, -- after the event's start
    signup = 6 * 3600,
    info = 3650 * 86400,
    tombstone = 3 * 86400,
  },

  -- Field types per record kind; a trailing "?" marks an optional field. Records also carry
  -- id, kind, by, t (stamp) and exp (expiry), and del=true when deleted.
  SCHEMA = {
    offer = { dungeon = "string", min = "number", max = "number", spots = "number", taken = "number",
      price = "number", start = "number", note = "string?" },
    ask = { offer = "string", note = "string?" },
    request = { want = "string", level = "number", price = "number" },
    avail = { roles = "list", level = "number?", zone = "string?" },
    help = { topic = "string", text = "string" },
    craft = { prof = "string", rank = "number", maxRank = "number", recipes = "list" },
    event = { title = "string", start = "number", size = "number", note = "string?" },
    signup = { event = "string", role = "string", tentative = "boolean?" },
    info = { rules = "string", welcome = "string", priceCap = "number", discord = "string?" },
  },

  ROLES = { "Quests", "Dungeons", "Crafting", "Summons", "New players", "Gold advice" },
  EVENT_ROLES = { "Tank", "Healer", "DPS" },
  EVENT_SIZES = { 5, 10, 20, 40 },
  -- Tanks, healers, DPS wanted for each event size.
  EVENT_NEEDS = { [5] = { 1, 1, 3 }, [10] = { 2, 3, 5 }, [20] = { 3, 5, 12 }, [40] = { 5, 10, 25 } },
  EVENT_DAYS = 28, -- how far ahead an event can be planned: the four weeks the calendar shows

  -- Dungeons a Horde guild runs, with their usual level ranges (about; the booster can change them).
  -- The Stockade is left out: it is inside Stormwind.
  DUNGEONS = {
    { "Ragefire Chasm", 13, 18 },
    { "Wailing Caverns", 17, 24 },
    { "The Deadmines", 17, 26 },
    { "Shadowfang Keep", 22, 30 },
    { "Blackfathom Deeps", 24, 32 },
    { "Gnomeregan", 29, 38 },
    { "Razorfen Kraul", 29, 38 },
    { "SM Graveyard", 26, 36 },
    { "SM Library", 29, 39 },
    { "SM Armory", 32, 42 },
    { "SM Cathedral", 35, 45 },
    { "Razorfen Downs", 37, 46 },
    { "Uldaman", 41, 51 },
    { "Zul'Farrak", 44, 54 },
    { "Maraudon", 46, 55 },
    { "Sunken Temple", 50, 56 },
    { "Blackrock Depths", 52, 60 },
    { "Lower Blackrock Spire", 55, 60 },
    { "Dire Maul", 55, 60 },
    { "Scholomance", 58, 60 },
    { "Stratholme", 58, 60 },
    { "Upper Blackrock Spire", 58, 60 },
    { "Other", 1, 60 },
  },

  DEFAULT_RULES = "Be nice in /g. No ninja looting. Boost prices for guildies stay under the cap. Help lowbies when you can.",
  DEFAULT_WELCOME = "Welcome to EUROKREM, %s! Type /ekr for boosts, helpers, crafters and events. Ask anything in /g.",

  UNVERIFIED = {
    TRADESKILL_API = "Which profession API the Forever client has (classic GetTradeSkillInfo/GetCraftInfo or retail C_TradeSkillUI); both are feature-detected.",
    INVITE_API = "Whether the Forever client has InviteUnit or C_PartyInfo.InviteUnit; both are feature-detected.",
    GUILD_JOIN_MSG = "That ERR_GUILD_JOIN_S is the system message shown when someone joins the guild.",
    CHAT_GUILD = "That SendChatMessage to GUILD from a button click is allowed on Forever.",
  },
}
