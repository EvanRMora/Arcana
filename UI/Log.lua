local _, ns = ...

local L = ns.L
local Theme = ns.Theme
local C = Theme.C
local W = ns.Widgets
local Log = ns.Log

local ROWS = 17
local DIR = { ["in"] = "<", out = ">", chat = "#" }

function ns.Pages.Log(page)
  local filter, offset, lines = "", 0, {}
  local pick = W.Button(page, "", 180, 22)
  pick:SetPoint("TOPLEFT")
  pick:SetScript("OnClick", function(self)
    local items = { { text = L["Everyone"], value = "" } }
    for _, name in ipairs(Log.Names()) do items[#items + 1] = { text = name, value = name } end
    W.Menu(self, items, function(v)
      filter = v
      offset = 0
      page:Refresh()
    end)
  end)
  local clear = W.Button(page, L["Clear log"], 90, 22)
  clear:SetPoint("TOPRIGHT")
  clear.tip = L["Shift-click to erase the message log."]
  clear:SetScript("OnClick", function()
    if IsShiftKeyDown() then
      Log.Clear()
      page:Refresh()
    end
  end)
  local info = Theme.Text(page, 11, C.dim)
  info:SetPoint("LEFT", pick, "RIGHT", 10, 0)
  info:SetPoint("RIGHT", clear, "LEFT", -10, 0)

  local holder = Theme.Panel(page, C.panel)
  holder:SetPoint("TOPLEFT", 0, -30)
  holder:SetPoint("BOTTOMRIGHT")
  local texts = {}
  for i = 1, ROWS do
    local fs = Theme.Text(holder, 11, C.text)
    fs:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 20)
    fs:SetPoint("RIGHT", holder, "RIGHT", -8, 0)
    texts[i] = fs
  end
  W.Wheel(holder, function() return offset end, function(v)
    offset = v
    page:Refresh()
  end, function() return math.max(0, #lines - ROWS) end)
  local off = Theme.Text(page, 12, C.dim)
  off:SetPoint("CENTER")
  off:SetText(L["The message log is off. Turn it on in Settings > Features."])

  function page:Refresh()
    local on = ns.Feature("log")
    off:SetShown(not on)
    holder:SetShown(on)
    pick:SetLabel(filter == "" and L["Everyone"] or filter)
    lines = Log.Lines(filter)
    offset = math.min(offset, math.max(0, #lines - ROWS))
    local last = #lines - offset
    for i = ROWS, 1, -1 do
      local line = lines[last - (ROWS - i)]
      local fs = texts[i]
      if line then
        local color = line.d == "out" and C.accent or (line.d == "chat" and C.dim or C.text)
        fs:SetText(string.format("%s %s %s  %s", Theme.Colorize(date("%H:%M", line.t), C.faint),
          Theme.Colorize(DIR[line.d] or "", C.faint), Theme.Colorize(line.n, C.gold), Theme.Colorize(line.m, color)))
      else
        fs:SetText("")
      end
    end
    info:SetText(string.format(L["%d lines, newest at the bottom. Scroll for older."], #lines))
  end
  ns.On("ARCANA_LOG", function() if page:IsShown() then page:Refresh() end end)
end
