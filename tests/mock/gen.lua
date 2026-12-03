local refdir = arg[1] or "ref"
local out = arg[2] or "tests/mock/api_data.lua"

local function load(name)
  local chunk = assert(loadfile(refdir .. "/" .. name))
  return chunk()
end

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

local REGION_KINDS = { Region = true, Texture = true, FontString = true, TextureBase = true, Line = true,
  MaskTexture = true }

local function resolve(W, field)
  local resolved = {}
  local function collect(kind, into, seen)
    if seen[kind] then return end
    seen[kind] = true
    local def = W[kind]
    if not def then return end
    for _, m in ipairs(def[field] or {}) do into[m] = true end
    for _, parent in ipairs(def.inherits or {}) do collect(parent, into, seen) end
  end
  for kind in pairs(W) do
    local into = {}
    collect(kind, into, {})
    if REGION_KINDS[kind] then
      collect("ScriptRegion", into, {})
      collect("ScriptRegionResizing", into, {})
    end
    resolved[kind] = into
  end
  return resolved
end

local buf = {}
local function w(s) buf[#buf + 1] = s end

local function list(name, set, indent)
  local keys = sortedKeys(set)
  for i, k in ipairs(keys) do keys[i] = string.format("%q", k) end
  w(string.format("%s%s = { %s },", indent, name, table.concat(keys, ", ")))
end

w("return {")
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local W = load("WidgetAPI_" .. flavor .. ".lua")
  local methods = resolve(W, "methods")
  local handlers = resolve(W, "handlers")
  local api = load("GlobalAPI_" .. flavor .. ".lua")
  local framexml = load("FrameXML_" .. flavor .. ".lua")[1]
  local frames = load("Frames_" .. flavor .. ".lua")[1]
  local events = load("Events_" .. flavor .. ".lua")
  local templates = load("Templates_" .. flavor .. ".lua")
  local enums = {}
  local enumChunk = assert(loadfile(refdir .. "/LuaEnum_" .. flavor .. ".lua"))
  setfenv(enumChunk, enums)
  enumChunk()
  w("  " .. flavor .. " = {")
  w("    widgets = {")
  for _, kind in ipairs(sortedKeys(methods)) do list(kind, methods[kind], "      ") end
  w("    },")
  w("    handlers = {")
  for _, kind in ipairs(sortedKeys(handlers)) do list(kind, handlers[kind], "      ") end
  w("    },")
  local names = {}
  for _, source in ipairs({ api[1], api[2] or {}, framexml, frames }) do
    for _, n in ipairs(source) do names[n] = true end
  end
  for k in pairs(enums) do names[k] = true end
  w("    globals = {")
  for _, n in ipairs(sortedKeys(names)) do w(string.format("      %q,", n)) end
  w("    },")
  local fns = {}
  for _, source in ipairs({ api[1], framexml }) do
    for _, n in ipairs(source) do fns[n] = true end
  end
  w("    functions = {")
  for _, n in ipairs(sortedKeys(fns)) do w(string.format("      %q,", n)) end
  w("    },")
  local luaset = {}
  for _, n in ipairs(api[2] or {}) do luaset[n] = true end
  w("    lua = {")
  for _, n in ipairs(sortedKeys(luaset)) do w(string.format("      %q,", n)) end
  w("    },")
  w("    events = {")
  for _, group in ipairs(sortedKeys(events)) do
    for _, e in ipairs(events[group]) do w(string.format("      %q,", e)) end
  end
  w("    },")
  w("    templates = {")
  for _, name in ipairs(sortedKeys(templates)) do
    w(string.format("      [%q] = %q,", name, templates[name].type or "Frame"))
  end
  w("    },")
  w("  },")
end
w("}")

local f = assert(io.open(out, "w"))
f:write(table.concat(buf, "\n"), "\n")
f:close()
print("wrote " .. out)

local dir = string.match(out, "^(.*)/[^/]*$") or "."

local function deprecatedNames(flavor)
  local names = {}
  local base = refdir .. "/ui_" .. flavor .. "/Interface/AddOns"
  local p = io.popen("find " .. base .. " -path '*Deprecated*' -name '*.lua' 2>/dev/null")
  for path in p:lines() do
    local fh = io.open(path)
    if fh then
      for line in fh:lines() do
        local name = string.match(line, "^%s*([%a_][%w_]*)%s*=%s*[%w_]") or string.match(line, "^%s*function%s+([%a_][%w_]*)%s*%(")
        if name and name ~= "local" then names[name] = true end
      end
      fh:close()
    end
  end
  p:close()
  return names
end

local function uiGlobals(flavor)
  local names = {}
  local base = refdir .. "/ui_" .. flavor .. "/Interface/AddOns"
  local p = io.popen("find " .. base .. " -name '*.lua' 2>/dev/null")
  for path in p:lines() do
    local fh = io.open(path)
    if fh then
      for line in fh:lines() do
        local name = string.match(line, "^([%a_][%w_]*)%s*=[^=]") or string.match(line, "^function%s+([%a_][%w_]*)[%.:%(]")
        if name and name ~= "local" then names[name] = true end
      end
      fh:close()
    end
  end
  p:close()
  return names
end

local ui = { "return {" }
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local keys = sortedKeys(uiGlobals(flavor))
  for i, k in ipairs(keys) do keys[i] = string.format("%q", k) end
  ui[#ui + 1] = string.format("  %s = { %s },", flavor, table.concat(keys, ", "))
end
ui[#ui + 1] = "}"
local uf = assert(io.open(dir .. "/ui_globals.lua", "w"))
uf:write(table.concat(ui, "\n"), "\n")
uf:close()
print("wrote " .. dir .. "/ui_globals.lua")

local dep = { "return {" }
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local names = deprecatedNames(flavor)
  local keys = sortedKeys(names)
  for i, k in ipairs(keys) do keys[i] = string.format("%q", k) end
  dep[#dep + 1] = string.format("  %s = { %s },", flavor, table.concat(keys, ", "))
end
dep[#dep + 1] = "}"
local df = assert(io.open(dir .. "/deprecated.lua", "w"))
df:write(table.concat(dep, "\n"), "\n")
df:close()
print("wrote " .. dir .. "/deprecated.lua")
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local strings = {}
  local chunk = assert(loadfile(refdir .. "/GlobalStrings_" .. flavor .. ".lua"))
  local sink = {}
  sink._G = sink
  setfenv(chunk, sink)
  chunk()
  sink._G = nil
  local lines = { "return {" }
  for _, key in ipairs(sortedKeys(sink)) do
    if type(key) == "string" and string.match(key, "^[%a_][%w_]*$") and type(sink[key]) == "string" then
      lines[#lines + 1] = string.format("  %s = %q,", key, sink[key])
      strings[#strings + 1] = key
    end
  end
  lines[#lines + 1] = "}"
  local path = dir .. "/strings_" .. flavor .. ".lua"
  local sf = assert(io.open(path, "w"))
  sf:write(table.concat(lines, "\n"), "\n")
  sf:close()
  print("wrote " .. path .. " (" .. #strings .. " strings)")
end
