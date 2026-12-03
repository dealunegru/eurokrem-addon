std = "lua51"
max_line_length = false
exclude_files = { "Eurokrem/Libs/**" }

-- WoW API the addon and its stubs touch. Later builders do not own this file: if a UI call is
-- missing here, report it instead of working around luacheck.
read_globals = {
  -- guild, roster, ranks
  "CanEditOfficerNote", "CanViewOfficerNote", "C_GuildInfo", "GetGuildInfo", "GetGuildRosterInfo",
  "GetGuildRosterLastOnline", "GetGuildRosterShowOffline", "GetNumGuildMembers", "GetRealmName",
  "GuildControlGetNumRanks", "GuildControlGetRankFlags", "GuildControlGetRankName", "GuildRoster",
  "GuildRosterSetOfficerNote", "GuildRosterSetPublicNote", "IsInGuild", "SetGuildRosterShowOffline",
  "QueryGuildEventLog", "GetNumGuildEvents", "GetGuildEventInfo", "UnitName", "UnitClass",
  -- raid
  "IsInRaid", "GetNumGroupMembers", "GetRaidRosterInfo",
  -- comms
  "C_ChatInfo", "Ambiguate", "SendChatMessage",
  -- time and Lua helpers WoW adds
  "GetTime", "GetServerTime", "GetFramerate", "date", "time", "format", "strsplit", "strtrim", "strjoin",
  "strlower", "strupper", "strsub", "strfind", "strmatch", "strlen", "strrep", "tContains", "tinsert",
  "tremove", "wipe", "floor", "ceil", "max", "min", "abs", "sort", "tconcat", "random", "mod",
  "geterrorhandler", "hooksecurefunc", "Enum", "LibStub", "hash_SlashCmdList", "Mixin", "CreateColor",
  -- UI
  "CreateFrame", "UIParent", "GameTooltip", "DEFAULT_CHAT_FRAME", "StaticPopup_Show", "StaticPopupDialogs",
  "UISpecialFrames", "C_Timer", "RAID_CLASS_COLORS", "CUSTOM_CLASS_COLORS", "GetClassColor",
  "CLASS_ICON_TCOORDS", "FauxScrollFrame_Update", "FauxScrollFrame_GetOffset", "FauxScrollFrame_OnVerticalScroll",
  "FauxScrollFrame_SetOffset", "FauxScrollFrameTemplate", "UIDropDownMenu_Initialize",
  "UIDropDownMenu_CreateInfo", "UIDropDownMenu_AddButton", "UIDropDownMenu_SetText",
  "UIDropDownMenu_SetWidth", "UIDropDownMenu_SetSelectedValue", "ToggleDropDownMenu", "CloseDropDownMenus",
  "UIDropDownMenu_JustifyText", "EasyMenu", "PlaySound", "SOUNDKIT", "IsShiftKeyDown", "IsControlKeyDown",
  "IsAltKeyDown", "GetCursorPosition", "InCombatLockdown", "ChatFrame_OpenChat", "ChatEdit_GetActiveWindow",
  "ChatEdit_InsertLink", "GetMouseFocus", "BackdropTemplateMixin", "GameFontNormal", "GameFontHighlight",
  "GameFontNormalSmall", "GameFontHighlightSmall", "GameFontDisable", "GameFontWhite", "STANDARD_TEXT_FONT",
  "SecondsToTime", "FONT_COLOR_CODE_CLOSE", "NORMAL_FONT_COLOR", "HIGHLIGHT_FONT_COLOR", "GRAY_FONT_COLOR",
  "RED_FONT_COLOR", "GREEN_FONT_COLOR", "ORANGE_FONT_COLOR", "YELLOW_FONT_COLOR", "WHITE_FONT_COLOR",
  "CLASS_SORT_ORDER", "LOCALIZED_CLASS_NAMES_MALE", "LOCALIZED_CLASS_NAMES_FEMALE",
  "GetAddOnMetadata", "C_AddOns", "GetBuildInfo", "WOW_PROJECT_ID", "WOW_PROJECT_CLASSIC",
  "WOW_PROJECT_BURNING_CRUSADE_CLASSIC", "WOW_PROJECT_MISTS_CLASSIC", "WOW_PROJECT_MAINLINE",
  -- EUROKREM: professions, party, chat, minimap
  "GetTradeSkillLine", "GetNumTradeSkills", "GetTradeSkillInfo", "GetCraftDisplaySkillLine", "GetNumCrafts",
  "GetCraftInfo", "C_TradeSkillUI", "C_PartyInfo", "InviteUnit", "ChatFrame_OpenChat", "GetGuildRosterMOTD",
  "ERR_GUILD_JOIN_S", "Minimap", "GameFontNormalLarge", "print", "UnitExists", "UnitIsPlayer", "UnitLevel",
  "UnitFactionGroup", "CreateFont",
}

-- Globals the addon owns. Top-level assignments in addon files (SLASH_* aliases, named frames)
-- are allowed; reading an undefined global is still an error.
globals = { "EurokremDB", "SlashCmdList" }
allow_defined_top = true

-- Test code: busted globals, and the stub writes WoW globals on purpose
files["spec/**/*.lua"] = {
  std = "+busted",
  allow_defined = true,
  globals = {
    "EurokremDB", "SlashCmdList", "GetTradeSkillLine", "GetNumTradeSkills", "GetTradeSkillInfo",
    "C_TradeSkillUI", "C_PartyInfo", "InviteUnit", "hash_SlashCmdList", "CreateFrame", "C_GuildInfo", "C_ChatInfo",
    "GuildPromote", "GuildDemote", "GuildUninvite", "GuildInvite", "LibStub", "ChatThrottleLib",
    "CanEditOfficerNote", "CanViewOfficerNote", "GuildRoster",
  },
}
