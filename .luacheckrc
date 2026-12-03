std = "lua51"
max_line_length = 120
codes = true

exclude_files = {
  "Libs/",
  ".release/",
  "tests/",
}

ignore = {
  "212/self",
}

globals = {
  "ArcanaDB",
  "Arcana",
  "SLASH_ARCANA1",
  "SLASH_ARCANA2",
  "SlashCmdList",
  "BINDING_HEADER_ARCANA",
  "BINDING_NAME_ARCANA_NEXTCUSTOMER",
  "BINDING_NAME_ARCANA_POSTAD",
  "BINDING_NAME_ARCANA_HELPER",
  "BINDING_NAME_ARCANA_MAIN",
  "BINDING_NAME_ARCANA_SHOP",
  "_G",
}

read_globals = {
  "C_ChatInfo", "C_Container", "C_Item", "C_PartyInfo", "C_Spell", "C_SpellBook", "C_Timer", "C_UnitAuras",
  "ClearCursor", "ClickTradeButton", "Constants", "CreateFrame", "DEFAULT_CHAT_FRAME", "ERR_ALREADY_IN_GROUP_S",
  "ERR_DECLINE_GROUP_S", "ERR_TRADE_COMPLETE", "GameTooltip", "GetBindingKey", "GetCVarBool", "GetChannelList",
  "GetCursorInfo", "GetItemCount", "GetItemIcon", "GetLocale", "GetMerchantItemInfo", "GetMerchantItemLink",
  "GetMerchantNumItems", "GetMoney", "GetNormalizedRealmName", "GetPlayerInfoByGUID", "GetRealZoneText",
  "GetSpellInfo", "GetTargetTradeMoney", "GetTime", "GetTradePlayerItemInfo", "GetTradePlayerItemLink",
  "InCombatLockdown", "InitiateTrade", "InviteUnit", "IsInGroup", "IsInRaid", "IsMouseButtonDown", "IsPlayerSpell",
  "IsShiftKeyDown", "IsSpellKnown", "IsUsableSpell", "LibStub", "MAX_PARTY_MEMBERS", "MAX_RAID_MEMBERS",
  "MerchantFrame", "PlaySound", "RAID_CLASS_COLORS", "SOUNDKIT", "SendChatMessage", "TradeFrameRecipientNameText",
  "UIFrameFadeIn", "UIFrameFadeOut", "UIParent", "UninviteUnit", "UnitFactionGroup", "UnitIsGroupLeader",
  "UnitLevel", "UnitName", "UnitPower", "UnitPowerMax", "UnitTokenFromGUID", "BuyMerchantItem", "date",
  "geterrorhandler", "issecretvalue", "time", "unpack", "WOW_PROJECT_CAMELOT", "WOW_PROJECT_ID", "Minimap", "GetCursorPosition", "C_MerchantFrame", "GetMerchantItemID",
}
