std = "lua51"
max_line_length = 160
max_code_line_length = 160
max_string_line_length = false
max_comment_line_length = false
codes = true

exclude_files = {
  "Libs/",
  ".release/",
  ".git/",
  "tests/mock/",
}

ignore = {
  "212/self",
  "212/_.*",
  "213/_.*",
}

globals = {
  "ArcanaDB",
  "Arcana",
  "SlashCmdList",
  "SLASH_ARCANA1",
  "SLASH_ARCANA2",
  "BINDING_HEADER_ARCANA",
  "BINDING_NAME_ARCANA_NEXTCUSTOMER",
  "BINDING_NAME_ARCANA_POSTAD",
  "BINDING_NAME_ARCANA_HELPER",
  "BINDING_NAME_ARCANA_MAIN",
  "BINDING_NAME_ARCANA_SHOP",
  "BINDING_NAME_ARCANA_BUSY",
}

local suffix = os.getenv("WOW_FLAVOR") and ("_" .. os.getenv("WOW_FLAVOR")) or ""
local base = os.getenv("WOW_GLOBALS") or "tests/mock/wow_globals.lua"
local ok, wow
for _, path in ipairs({ base:gsub("%.lua$", suffix .. ".lua"), base }) do
  ok, wow = pcall(dofile, path)
  if ok then break end
end
if not ok then error("luacheckrc: " .. base .. " not found, set WOW_GLOBALS") end
read_globals = wow

globals._G = {
  fields = {
    ["BINDING_NAME_CLICK ArcanaNextButton:LeftButton"] = { read_only = false },
  },
  other_fields = false,
}
for _, name in ipairs(globals) do globals._G.fields[name] = { read_only = false } end
for _, name in ipairs(read_globals) do globals._G.fields[name] = { read_only = true, other_fields = true } end

files["tests/"] = {
  std = "lua51",
  globals = { "_G", "arg", "os", "io", "package", "debug" },
  ignore = { "211", "212", "213", "311", "411", "421", "431", "432" },
}
