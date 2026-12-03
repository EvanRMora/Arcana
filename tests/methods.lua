local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "."
local root = arg[1] or "."
local data = dofile(here .. "/mock/api_data.lua")

local known = {}
for _, flavor in ipairs({ "classic_era", "forever" }) do
  local all = {}
  for _, methods in pairs(data[flavor].widgets) do
    for _, m in ipairs(methods) do all[m] = true end
  end
  for _, m in ipairs({ "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetSpellByID", "SetItemByID",
    "SetHyperlink", "SetMerchantItem", "SetTradePlayerItem", "SetBagItem", "SetUnit" }) do
    all[m] = true
  end
  known[flavor] = all
end

local own = {
  NewDataObject = true, GetDataObjectByName = true, DataObjectIterator = true, Register = true, Show = true,
  Hide = true, IsRegistered = true, Lock = true, Unlock = true, Refresh = true, GetMinimapButton = true,
  NewLibrary = true, GetLibrary = true, IterateLibraries = true, RegisterCallback = true, UnregisterCallback = true,
  Fire = true, New = true,
}
local files = {}
local p = io.popen('cd "' .. root .. '" && find . -name "*.lua" -not -path "./tests/*" -not -path "./Libs/*" ' ..
  '-not -path "./.git/*" | sort')
for path in p:lines() do files[#files + 1] = path:gsub("^%./", "") end
p:close()

local sources = {}
for _, file in ipairs(files) do
  local f = io.open(root .. "/" .. file)
  local text = f:read("*a")
  f:close()
  sources[file] = text
  for name in text:gmatch("function%s+[%w_%.]+:([%w_]+)%s*%(") do own[name] = true end
  for name in text:gmatch("function%s+[%w_]+%.([%w_]+)%s*%(") do own[name] = true end
  for name in text:gmatch("[%.:]([%u][%w_]*)%s*=%s*function") do own[name] = true end
  for name in text:gmatch("([%u][%w_]*)%s*=%s*function") do own[name] = true end
end

local findings = {}
for _, file in ipairs(files) do
  local n = 0
  for line in (sources[file] .. "\n"):gmatch("(.-)\n") do
    n = n + 1
    for name in line:gmatch(":([%u][%w_]*)%s*%(") do
      if not own[name] then
        local era, forever = known.classic_era[name], known.forever[name]
        if not era or not forever then
          findings[#findings + 1] = string.format("%s:%d  %s  classic_era=%s forever=%s", file, n, name,
            era and "yes" or "NO", forever and "yes" or "NO")
        end
      end
    end
  end
end

if #findings == 0 then
  print("static widget scan: every :Method( call exists in both flavors (" .. #files .. " files)")
else
  print("static widget scan: methods missing from a flavor's widget API:")
  for _, line in ipairs(findings) do print("  " .. line) end
end
