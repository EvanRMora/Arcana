local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "."
local data = dofile(here .. "/api_data.lua")
local dep = dofile(here .. "/deprecated.lua")
local uiNames = dofile(here .. "/ui_globals.lua")
local out = arg[1] or (here .. "/wow_globals.lua")

local function collect(flavor)
  local set = {}
  for _, n in ipairs(data[flavor].globals) do
    local root = n:match("^([%a_][%w_]*)")
    if root then set[root] = true end
  end
  for _, n in ipairs(dep[flavor]) do set[n] = true end
  for _, n in ipairs(uiNames[flavor]) do set[n] = true end
  local strings = dofile(here .. "/strings_" .. flavor .. ".lua")
  for k in pairs(strings) do set[k] = true end
  local extra = { "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WOW_PROJECT_CLASSIC", "WOW_PROJECT_CAMELOT",
    "MAX_PARTY_MEMBERS", "MAX_RAID_MEMBERS", "SOUNDKIT", "RAID_CLASS_COLORS", "SlashCmdList", "UISpecialFrames",
    "DEFAULT_CHAT_FRAME", "TradeFrameRecipientNameText", "Minimap", "Enum", "Constants", "LibStub" }
  for _, n in ipairs(extra) do set[n] = true end
  return set
end

local function write(path, set)
  local keys = {}
  for k in pairs(set) do keys[#keys + 1] = k end
  table.sort(keys)
  local f = assert(io.open(path, "w"))
  f:write("return {\n")
  for _, k in ipairs(keys) do f:write(string.format("  %q,\n", k)) end
  f:write("}\n")
  f:close()
  print("wrote " .. path .. " (" .. #keys .. " names)")
end

local union = {}
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local set = collect(flavor)
  for k in pairs(set) do union[k] = true end
  write(out:gsub("%.lua$", "_" .. flavor .. ".lua"), set)
end
write(out, union)
