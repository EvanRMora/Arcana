local M = {}

local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "."
M.dir = here

local function set(list)
  local out = {}
  for _, v in ipairs(list or {}) do out[v] = true end
  return out
end

local function where()
  for l = 2, 16 do
    local info = debug.getinfo(l, "Sl")
    if not info then break end
    if info.short_src and not info.short_src:find("mock/wow.lua", 1, true) and info.what ~= "C"
      and info.what ~= "tail" and (info.currentline or -1) > 0 then
      return info.short_src .. ":" .. (info.currentline or 0)
    end
  end
  return "?"
end

local POINTS = set({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" })
local STRATA = set({ "WORLD", "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG",
  "TOOLTIP", "PARENT", "BLIZZARD" })
local LAYERS = set({ "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY", "HIGHLIGHT" })
local CLICKS = set({ "AnyUp", "AnyDown", "LeftButtonUp", "LeftButtonDown", "RightButtonUp", "RightButtonDown",
  "MiddleButtonUp", "MiddleButtonDown", "Button4Up", "Button4Down", "Button5Up", "Button5Down" })
local CHAT_TYPES = set({ "SAY", "EMOTE", "YELL", "PARTY", "RAID", "RAID_WARNING", "INSTANCE_CHAT", "GUILD", "OFFICER",
  "WHISPER", "CHANNEL", "AFK", "DND", "VOICE_TEXT", "BN_WHISPER" })
local HARDWARE_CHAT = set({ "SAY", "YELL", "CHANNEL" })
local PROTECTED_IN_COMBAT = set({ "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize",
  "SetWidth", "SetHeight", "SetScale", "SetParent", "EnableMouse", "SetFrameStrata", "SetFrameLevel" })
local MIXINS = {
  BackdropTemplate = { "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "GetBackdrop", "GetBackdropColor",
    "GetBackdropBorderColor", "ApplyBackdrop", "ClearBackdrop", "OnBackdropLoaded", "OnBackdropSizeChanged",
    "SetupTextureCoordinates", "SetBorderBlendMode", "HasBackdropInfo" },
  GameTooltip = { "SetSpellByID", "SetItemByID", "SetMerchantItem", "SetTradePlayerItem", "SetTradeTargetItem",
    "SetInventoryItem", "SetBagItem", "SetUnit", "SetHyperlink", "SetAction", "SetUnitAura", "SetUnitBuff",
    "SetUnitDebuff", "SetSpellBookItem", "SetLootItem", "SetQuestItem", "SetQuestLogItem", "SetToyByItemID" },
}

M.data = nil
M.flavor = nil
M.state = nil
M.log = nil

local api, widgets, handlers, events, templates, deprecated, fnames, uiNames
local S = setmetatable({}, { __mode = "k" })
local classes = {}
local frameKinds = {}

local function record(kind, entry)
  local list = M.log[kind]
  list[#list + 1] = entry
  return entry
end

local function report(err)
  local handler = M.state.errorHandler
  if handler then handler(err) end
end

local function safecall(fn, ...)
  local args, n = { ... }, select("#", ...)
  local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, function(e)
    return debug.traceback(tostring(e), 2)
  end)
  if not ok then report(err) end
  return ok
end

local function isSecureTemplate(name)
  return name:find("^Secure") ~= nil
end

local function visible(obj)
  local s = S[obj]
  while s do
    if not s.shown then return false end
    if not s.parent then return true end
    s = S[s.parent]
  end
  return false
end

local function guarded(obj)
  local s = S[obj]
  if s.protected then return true end
  return s.protectedChildren and s.protectedChildren > 0
end

local function block(obj, method)
  local s = S[obj]
  local entry = record("blocked", { what = (s.name or s.kind) .. ":" .. method, at = where(),
    reason = "protected frame changed in combat" })
  M.fire("ADDON_ACTION_BLOCKED", M.addonName or "?", entry.what)
end

local function markProtected(obj)
  local p = S[obj].parent
  while p do
    local ps = S[p]
    ps.protectedChildren = (ps.protectedChildren or 0) + 1
    p = ps.parent
  end
end

local function runScript(obj, name, ...)
  local s = S[obj]
  local fn = s.scripts[name]
  if fn then safecall(fn, obj, ...) end
  local hooks = s.hooks[name]
  if hooks then
    for _, hook in ipairs(hooks) do safecall(hook, obj, ...) end
  end
end
M.runScript = runScript

local function newObject(kind, extra)
  local cls = classes[kind]
  if not cls then error("mock: no widget class " .. tostring(kind), 3) end
  local obj = setmetatable({}, cls.mt)
  S[obj] = {
    kind = kind, scripts = {}, hooks = {}, attrs = {}, points = {}, shown = true, alpha = 1, scale = 1,
    width = 0, height = 0, events = {}, children = {}, regions = {}, mixins = {}, enabled = true,
  }
  if extra then for k, v in pairs(extra) do S[obj][k] = v end end
  return obj
end

local impl = {}

local function method(kinds, name, fn)
  for kind in kinds:gmatch("%S+") do
    impl[kind] = impl[kind] or {}
    impl[kind][name] = fn
  end
end

local ALL = "Region FontString Texture Frame"
local FRAMES = "Frame"

method(ALL, "GetName", function(self) return S[self].name end)
method(ALL, "GetDebugName", function(self) return S[self].name or S[self].kind end)
method(ALL, "GetObjectType", function(self) return S[self].kind end)
method(ALL, "IsObjectType", function(self, t)
  local c = classes[S[self].kind]
  return c.isa[t] == true
end)
method(ALL, "GetParent", function(self) return S[self].parent end)
method(ALL, "IsForbidden", function() return false end)
method(ALL, "IsProtected", function(self)
  local s = S[self]
  return guarded(self) or false, s.protected or false
end)
method(ALL, "SetParent", function(self, parent)
  local s = S[self]
  if s.parent then
    local old = S[s.parent].children
    for i = #old, 1, -1 do if old[i] == self then table.remove(old, i) end end
  end
  s.parent = parent
  if parent then table.insert(S[parent].children, self) end
end)
method(ALL, "Show", function(self)
  local s = S[self]
  if s.shown then return end
  s.shown = true
  if visible(self) then runScript(self, "OnShow") end
end)
method(ALL, "Hide", function(self)
  local s = S[self]
  if not s.shown then return end
  local was = visible(self)
  s.shown = false
  if was then runScript(self, "OnHide") end
end)
method(ALL, "SetShown", function(self, show)
  if show then self:Show() else self:Hide() end
end)
method(ALL, "IsShown", function(self) return S[self].shown end)
method(ALL, "IsVisible", function(self) return visible(self) end)
method(ALL, "SetAlpha", function(self, a)
  if type(a) ~= "number" then error("SetAlpha: number expected, got " .. type(a), 2) end
  S[self].alpha = math.max(0, math.min(1, a))
end)
method(ALL, "GetAlpha", function(self) return S[self].alpha end)
method(ALL, "GetEffectiveAlpha", function(self) return S[self].alpha end)

local function checkPoint(p)
  if type(p) ~= "string" or not POINTS[p:upper()] then error("SetPoint: invalid anchor point " .. tostring(p), 3) end
end

method(ALL, "SetPoint", function(self, point, rel, relPoint, x, y)
  checkPoint(point)
  local s = S[self]
  if type(rel) == "number" then
    rel, relPoint, x, y = nil, point, rel, relPoint
  elseif type(rel) == "string" then
    local resolved = rawget(M.G, rel)
    if not resolved then error("SetPoint: unknown relative frame name " .. rel, 2) end
    rel = resolved
  end
  if type(relPoint) == "number" then relPoint, x, y = point, relPoint, x end
  if relPoint ~= nil then checkPoint(relPoint) end
  if rel == self then error("SetPoint: cannot anchor to itself", 2) end
  if rel ~= nil and not S[rel] then error("SetPoint: relative is not a region", 2) end
  for i = #s.points, 1, -1 do if s.points[i][1] == point then table.remove(s.points, i) end end
  s.points[#s.points + 1] = { point, rel or s.parent, relPoint or point, x or 0, y or 0 }
end)
method(ALL, "SetAllPoints", function(self, rel)
  local s = S[self]
  s.points = { { "TOPLEFT", rel or s.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel or s.parent, "BOTTOMRIGHT", 0, 0 } }
end)
method(ALL, "ClearAllPoints", function(self) S[self].points = {} end)
method(ALL, "ClearPoint", function(self, p)
  local pts = S[self].points
  for i = #pts, 1, -1 do if pts[i][1] == p then table.remove(pts, i) end end
end)
method(ALL, "GetNumPoints", function(self) return #S[self].points end)
method(ALL, "GetPoint", function(self, i)
  local p = S[self].points[i or 1]
  if p then return p[1], p[2], p[3], p[4], p[5] end
end)
method(ALL, "SetSize", function(self, w, h)
  if type(w) ~= "number" or type(h) ~= "number" then error("SetSize: numbers expected", 2) end
  S[self].width, S[self].height = w, h
end)
method(ALL, "SetWidth", function(self, w)
  if type(w) ~= "number" then error("SetWidth: number expected, got " .. type(w), 2) end
  S[self].width = w
end)
method(ALL, "SetHeight", function(self, h)
  if type(h) ~= "number" then error("SetHeight: number expected, got " .. type(h), 2) end
  S[self].height = h
end)
local HCLASS = { LEFT = "L", TOPLEFT = "L", BOTTOMLEFT = "L", RIGHT = "R", TOPRIGHT = "R", BOTTOMRIGHT = "R",
  CENTER = "C", TOP = "C", BOTTOM = "C" }
local VCLASS = { TOP = "T", TOPLEFT = "T", TOPRIGHT = "T", BOTTOM = "B", BOTTOMLEFT = "B", BOTTOMRIGHT = "B",
  CENTER = "C", LEFT = "C", RIGHT = "C" }

local function ownWidth(obj)
  local s = S[obj]
  if s.width > 0 then return s.width end
  if s.kind == "FontString" then return #(s.text or "") * 6 end
  return 0
end

local function ownHeight(obj)
  local s = S[obj]
  if s.height > 0 then return s.height end
  if s.kind == "FontString" then return 12 end
  return 0
end

local function rect(obj, depth)
  depth = depth or 0
  local s = S[obj]
  if not s or depth > 60 then return nil end
  if s.name == "UIParent" and not s.parent then return 0, s.width, s.height, 0 end
  if #s.points == 0 then return nil end
  local hx, vy = {}, {}
  for _, p in ipairs(s.points) do
    local rel = p[2] or rawget(M.G, "UIParent")
    local l, r, t, b = rect(rel, depth + 1)
    if not l then return nil end
    local rp = p[3]
    local ax = (HCLASS[rp] == "L" and l) or (HCLASS[rp] == "R" and r) or (l + r) / 2
    local ay = (VCLASS[rp] == "T" and t) or (VCLASS[rp] == "B" and b) or (t + b) / 2
    hx[HCLASS[p[1]]] = ax + (p[4] or 0)
    vy[VCLASS[p[1]]] = ay + (p[5] or 0)
  end
  local w, h = ownWidth(obj), ownHeight(obj)
  local left, right, top, bottom
  if hx.L and hx.R then
    left, right = hx.L, hx.R
  elseif hx.L then
    left, right = hx.L, hx.L + w
  elseif hx.R then
    left, right = hx.R - w, hx.R
  else
    left, right = hx.C - w / 2, hx.C + w / 2
  end
  if vy.T and vy.B then
    top, bottom = vy.T, vy.B
  elseif vy.T then
    top, bottom = vy.T, vy.T - h
  elseif vy.B then
    top, bottom = vy.B + h, vy.B
  else
    top, bottom = vy.C + h / 2, vy.C - h / 2
  end
  return left, right, top, bottom
end
M.rect = rect

local function bothH(obj)
  local seen = {}
  for _, p in ipairs(S[obj].points) do seen[HCLASS[p[1]]] = true end
  return seen.L and seen.R
end
M.stretchesH = bothH

method(ALL, "GetWidth", function(self)
  local l, r = rect(self)
  if l and bothH(self) then return r - l end
  return S[self].width
end)
method(ALL, "GetHeight", function(self)
  local _, _, t, b = rect(self)
  if t and #S[self].points > 1 then return t - b end
  return S[self].height > 0 and S[self].height or 20
end)
method(ALL, "GetSize", function(self) return self:GetWidth(), self:GetHeight() end)
method(ALL, "GetCenter", function(self)
  local l, r, t, b = rect(self)
  if not l then return nil end
  return (l + r) / 2, (t + b) / 2
end)
method(ALL, "GetLeft", function(self) return (rect(self)) end)
method(ALL, "GetRight", function(self) return select(2, rect(self)) end)
method(ALL, "GetTop", function(self) return select(3, rect(self)) end)
method(ALL, "GetBottom", function(self) return select(4, rect(self)) end)
method(ALL, "GetRect", function(self)
  local l, r, t, b = rect(self)
  if not l then return nil end
  return l, b, r - l, t - b
end)
method(ALL, "IsMouseOver", function() return false end)
method(ALL, "GetScale", function(self) return S[self].scale end)
method(ALL, "GetEffectiveScale", function(self)
  local scale, s = 1, S[self]
  while s do
    scale = scale * (s.scale or 1)
    s = s.parent and S[s.parent]
  end
  return scale
end)
method(ALL, "SetIgnoreParentAlpha", function() end)
method(ALL, "SetIgnoreParentScale", function() end)

method("Region Texture FontString", "SetDrawLayer", function(self, layer)
  if layer and not LAYERS[layer] then error("SetDrawLayer: invalid layer " .. tostring(layer), 2) end
  S[self].layer = layer
end)
method("Region Texture FontString", "GetDrawLayer", function(self) return S[self].layer or "ARTWORK", 0 end)
method("Region Texture FontString", "SetVertexColor", function(self, r, g, b, a)
  if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
    error("SetVertexColor: r, g, b numbers expected", 2)
  end
  S[self].color = { r, g, b, a or 1 }
end)
method("Region Texture FontString", "GetVertexColor", function(self)
  local c = S[self].color or { 1, 1, 1, 1 }
  return c[1], c[2], c[3], c[4]
end)

method("Texture", "SetTexture", function(self, tex)
  if tex ~= nil and type(tex) ~= "string" and type(tex) ~= "number" then
    error("SetTexture: string or fileID expected, got " .. type(tex), 2)
  end
  S[self].texture = tex
  return true
end)
method("Texture", "GetTexture", function(self) return S[self].texture end)
method("Texture", "GetTextureFileID", function(self) return type(S[self].texture) == "number" and S[self].texture or 0 end)
method("Texture", "SetColorTexture", function(self, r, g, b, a) S[self].color = { r, g, b, a or 1 } end)
method("Texture", "SetTexCoord", function(self, ...)
  local n = select("#", ...)
  if n ~= 4 and n ~= 8 then error("SetTexCoord: 4 or 8 numbers expected, got " .. n, 2) end
  S[self].texcoord = { ... }
end)
method("Texture", "GetTexCoord", function(self) return unpack(S[self].texcoord or { 0, 1, 0, 1 }) end)
method("Texture", "SetAtlas", function(self, atlas) S[self].texture = atlas return true end)
method("Texture", "SetSnapToPixelGrid", function() end)
method("Texture", "SetTexelSnappingBias", function() end)
method("Texture", "SetDesaturated", function(self, v) S[self].desaturated = v end)
method("Texture", "SetBlendMode", function() end)
method("Texture", "SetRotation", function() end)

local function textOf(v)
  if v == nil then return "" end
  if type(v) ~= "string" and type(v) ~= "number" then error("SetText: string expected, got " .. type(v), 3) end
  return tostring(v)
end

method("FontString", "SetText", function(self, t) S[self].text = textOf(t) end)
method("FontString", "GetText", function(self) return S[self].text end)
method("FontString", "SetFormattedText", function(self, fmt, ...) S[self].text = string.format(fmt, ...) end)
method("FontString", "SetFont", function(self, file, size, flags)
  if type(file) ~= "string" or type(size) ~= "number" then error("SetFont: path and size expected", 2) end
  if flags ~= nil and type(flags) ~= "string" then error("SetFont: flags must be a string", 2) end
  S[self].font = { file, size, flags }
  return true
end)
method("FontString", "GetFont", function(self) local f = S[self].font or {} return f[1], f[2], f[3] end)
method("FontString", "SetFontObject", function(self, f) S[self].fontObject = f end)
method("FontString", "SetTextColor", function(self, r, g, b, a)
  if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
    error("SetTextColor: r, g, b numbers expected", 2)
  end
  S[self].textColor = { r, g, b, a or 1 }
end)
method("FontString", "GetTextColor", function(self) local c = S[self].textColor or { 1, 1, 1, 1 } return unpack(c) end)
method("FontString", "SetJustifyH", function(self, v)
  if v ~= "LEFT" and v ~= "CENTER" and v ~= "RIGHT" then error("SetJustifyH: invalid value " .. tostring(v), 2) end
end)
method("FontString", "SetJustifyV", function(self, v)
  if v ~= "TOP" and v ~= "MIDDLE" and v ~= "BOTTOM" then error("SetJustifyV: invalid value " .. tostring(v), 2) end
end)
method("FontString", "SetWordWrap", function() end)
method("FontString", "SetNonSpaceWrap", function() end)
method("FontString", "SetMaxLines", function() end)
method("FontString", "SetShadowOffset", function() end)
method("FontString", "SetShadowColor", function() end)
method("FontString", "SetSpacing", function() end)
method("FontString", "GetStringWidth", function(self) return #(S[self].text or "") * 6 end)
method("FontString", "GetStringHeight", function() return 12 end)
method("FontString", "GetUnboundedStringWidth", function(self) return #(S[self].text or "") * 6 end)
method("FontString", "IsTruncated", function() return false end)

local function createRegion(self, kind, name, layer)
  if layer ~= nil and not LAYERS[layer] then error(kind .. ": invalid draw layer " .. tostring(layer), 3) end
  local r = newObject(kind, { parent = self, layer = layer, text = "" })
  if name then
    name = name:gsub("%$parent", S[self].name or "")
    S[r].name = name
    rawset(M.G, name, r)
  end
  table.insert(S[self].regions, r)
  return r
end

method(FRAMES, "CreateTexture", function(self, name, layer) return createRegion(self, "Texture", name, layer) end)
method(FRAMES, "CreateFontString", function(self, name, layer) return createRegion(self, "FontString", name, layer) end)
method(FRAMES, "CreateMaskTexture", function(self, name, layer) return createRegion(self, "Texture", name, layer) end)
method(FRAMES, "CreateLine", function(self, name, layer) return createRegion(self, "Texture", name, layer) end)
method(FRAMES, "GetChildren", function(self) return unpack(S[self].children) end)
method(FRAMES, "GetNumChildren", function(self) return #S[self].children end)
method(FRAMES, "GetRegions", function(self) return unpack(S[self].regions) end)

method(FRAMES, "SetScript", function(self, name, fn)
  local s = S[self]
  if not classes[s.kind].handlers[name] then
    error(string.format("%s:SetScript(): %s does not have a %q script", s.kind, s.kind, tostring(name)), 2)
  end
  if fn ~= nil and type(fn) ~= "function" then error("SetScript: function expected", 2) end
  s.scripts[name] = fn
  if name == "OnUpdate" then M.state.updaters[self] = fn and true or nil end
end)
method(FRAMES, "GetScript", function(self, name) return S[self].scripts[name] end)
method(FRAMES, "HasScript", function(self, name) return classes[S[self].kind].handlers[name] == true end)
method(FRAMES, "HookScript", function(self, name, fn)
  local s = S[self]
  if not classes[s.kind].handlers[name] then
    error(string.format("%s:HookScript(): %s does not have a %q script", s.kind, s.kind, tostring(name)), 2)
  end
  s.hooks[name] = s.hooks[name] or {}
  table.insert(s.hooks[name], fn)
  if name == "OnUpdate" then M.state.updaters[self] = true end
end)

local function registerEvent(self, event)
  if type(event) ~= "string" or not events[event] then
    record("badEvents", { name = tostring(event), at = where() })
    error(string.format("%s:RegisterEvent(): Attempt to register unknown event %q", S[self].kind, tostring(event)), 3)
  end
  local reg = M.state.registry
  if not S[self].events[event] then
    S[self].events[event] = true
    reg[event] = reg[event] or {}
    table.insert(reg[event], self)
  end
  return true
end

method(FRAMES, "RegisterEvent", function(self, event) return registerEvent(self, event) end)
method(FRAMES, "RegisterUnitEvent", function(self, event) return registerEvent(self, event) end)
method(FRAMES, "UnregisterEvent", function(self, event)
  S[self].events[event] = nil
  local list = M.state.registry[event] or {}
  for i = #list, 1, -1 do if list[i] == self then table.remove(list, i) end end
end)
method(FRAMES, "UnregisterAllEvents", function(self)
  for event in pairs(S[self].events) do self:UnregisterEvent(event) end
end)
method(FRAMES, "IsEventRegistered", function(self, event) return S[self].events[event] == true end)
method(FRAMES, "SetAttribute", function(self, key, value)
  S[self].attrs[key] = value
  runScript(self, "OnAttributeChanged", key, value)
end)
method(FRAMES, "GetAttribute", function(self, key) return S[self].attrs[key] end)
method(FRAMES, "SetFrameStrata", function(self, strata)
  if not STRATA[strata] then error("SetFrameStrata: invalid strata " .. tostring(strata), 2) end
  S[self].strata = strata
end)
method(FRAMES, "GetFrameStrata", function(self) return S[self].strata or "MEDIUM" end)
method(FRAMES, "SetFrameLevel", function(self, l) S[self].level = l end)
method(FRAMES, "GetFrameLevel", function(self) return S[self].level or 1 end)
method(FRAMES, "SetScale", function(self, scale)
  if type(scale) ~= "number" or scale <= 0 then error("SetScale: scale must be > 0", 2) end
  S[self].scale = scale
end)
method(FRAMES, "EnableMouse", function(self, v) S[self].mouse = v and true or false end)
method(FRAMES, "IsMouseEnabled", function(self) return S[self].mouse == true end)
method(FRAMES, "EnableMouseWheel", function() end)
method(FRAMES, "EnableKeyboard", function() end)
method(FRAMES, "SetPropagateKeyboardInput", function() end)
method(FRAMES, "SetMovable", function(self, v) S[self].movable = v and true or false end)
method(FRAMES, "IsMovable", function(self) return S[self].movable == true end)
method(FRAMES, "SetResizable", function(self, v) S[self].resizable = v end)
method(FRAMES, "SetClampedToScreen", function() end)
method(FRAMES, "SetToplevel", function() end)
method(FRAMES, "SetID", function(self, id) S[self].id = id end)
method(FRAMES, "GetID", function(self) return S[self].id or 0 end)
method(FRAMES, "RegisterForDrag", function(self, ...)
  for i = 1, select("#", ...) do
    local b = select(i, ...)
    if not CLICKS[b .. "Up"] and not CLICKS[b] then error("RegisterForDrag: invalid button " .. tostring(b), 2) end
  end
end)
method(FRAMES, "StartMoving", function(self)
  if not S[self].movable then error(S[self].kind .. ":StartMoving(): frame is not movable", 2) end
  S[self].moving = true
end)
method(FRAMES, "StartSizing", function(self) S[self].moving = true end)
method(FRAMES, "StopMovingOrSizing", function(self) S[self].moving = false end)
method(FRAMES, "SetUserPlaced", function() end)
method(FRAMES, "Raise", function() end)
method(FRAMES, "Lower", function() end)
method(FRAMES, "SetHitRectInsets", function() end)
method(FRAMES, "SetClipsChildren", function() end)
method(FRAMES, "SetFixedFrameStrata", function() end)
method(FRAMES, "SetFixedFrameLevel", function() end)
method(FRAMES, "CreateAnimationGroup", function(self)
  return M.stubObject("AnimationGroup")
end)

method("Button", "RegisterForClicks", function(self, ...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if not CLICKS[v] then error("RegisterForClicks: invalid value " .. tostring(v), 2) end
  end
  S[self].clicks = { ... }
end)
method("Button", "Enable", function(self)
  if not S[self].enabled then S[self].enabled = true runScript(self, "OnEnable") end
end)
method("Button", "Disable", function(self)
  if S[self].enabled then S[self].enabled = false runScript(self, "OnDisable") end
end)
method("Button", "SetEnabled", function(self, v) if v then self:Enable() else self:Disable() end end)
method("Button", "IsEnabled", function(self) return S[self].enabled end)
method("Button", "SetText", function(self, t) S[self].text = textOf(t) end)
method("Button", "GetText", function(self) return S[self].text end)
method("Button", "Click", function(self, button, down) M.click(self, button, down, true) end)
method("Button", "SetNormalTexture", function(self, t) S[self].normal = t end)
method("Button", "SetHighlightTexture", function(self, t) S[self].highlight = t end)
method("Button", "SetPushedTexture", function(self, t) S[self].pushed = t end)
method("Button", "SetDisabledTexture", function(self, t) S[self].disabled = t end)
method("Button", "GetFontString", function(self) return S[self].fontString end)
method("Button", "SetFontString", function(self, fs) S[self].fontString = fs end)
method("Button", "SetNormalFontObject", function() end)
method("Button", "SetHighlightFontObject", function() end)
method("Button", "SetDisabledFontObject", function() end)
method("Button", "LockHighlight", function() end)
method("Button", "UnlockHighlight", function() end)
method("Button", "SetButtonState", function() end)
method("CheckButton", "SetChecked", function(self, v) S[self].checked = v and true or false end)
method("CheckButton", "GetChecked", function(self) return S[self].checked == true end)

method("EditBox", "SetText", function(self, t)
  S[self].text = textOf(t)
  runScript(self, "OnTextChanged", false)
end)
method("EditBox", "GetText", function(self) return S[self].text or "" end)
method("EditBox", "Insert", function(self, t) S[self].text = (S[self].text or "") .. t end)
method("EditBox", "SetFocus", function(self)
  if M.state.focus == self then return end
  if M.state.focus then M.state.focus:ClearFocus() end
  M.state.focus = self
  runScript(self, "OnEditFocusGained")
end)
method("EditBox", "ClearFocus", function(self)
  if M.state.focus ~= self then return end
  M.state.focus = nil
  runScript(self, "OnEditFocusLost")
end)
method("EditBox", "HasFocus", function(self) return M.state.focus == self end)
method("EditBox", "SetFont", impl.FontString.SetFont)
method("EditBox", "SetTextColor", impl.FontString.SetTextColor)
method("EditBox", "SetJustifyH", impl.FontString.SetJustifyH)
method("EditBox", "SetFontObject", function() end)
method("EditBox", "SetMultiLine", function(self, v) S[self].multi = v end)
method("EditBox", "IsMultiLine", function(self) return S[self].multi == true end)
method("EditBox", "SetAutoFocus", function(self, v) S[self].autofocus = v end)
method("EditBox", "SetMaxLetters", function() end)
method("EditBox", "SetNumeric", function() end)
method("EditBox", "SetCursorPosition", function() end)
method("EditBox", "HighlightText", function() end)
method("EditBox", "SetTextInsets", function() end)
method("EditBox", "GetNumber", function(self) return tonumber(S[self].text) or 0 end)

method("Slider", "SetMinMaxValues", function(self, lo, hi)
  if type(lo) ~= "number" or type(hi) ~= "number" or lo > hi then error("SetMinMaxValues: invalid range", 2) end
  S[self].min, S[self].max = lo, hi
end)
method("Slider", "GetMinMaxValues", function(self) return S[self].min or 0, S[self].max or 0 end)
method("Slider", "SetValue", function(self, v)
  if type(v) ~= "number" then error("SetValue: number expected, got " .. type(v), 2) end
  local s = S[self]
  v = math.max(s.min or 0, math.min(s.max or 0, v))
  if s.value ~= v then
    s.value = v
    runScript(self, "OnValueChanged", v, false)
  end
end)
method("Slider", "GetValue", function(self) return S[self].value or 0 end)
method("Slider", "SetValueStep", function(self, v) S[self].step = v end)
method("Slider", "GetValueStep", function(self) return S[self].step or 0 end)
method("Slider", "SetObeyStepOnDrag", function() end)
method("Slider", "SetOrientation", function(self, o)
  if o ~= "HORIZONTAL" and o ~= "VERTICAL" then error("SetOrientation: invalid " .. tostring(o), 2) end
end)
method("Slider", "SetThumbTexture", function(self, t) S[self].thumb = t end)
method("Slider", "GetThumbTexture", function(self) return S[self].thumb end)
method("Slider", "SetStepsPerPage", function() end)
method("StatusBar", "SetMinMaxValues", impl.Slider.SetMinMaxValues)
method("StatusBar", "GetMinMaxValues", impl.Slider.GetMinMaxValues)
method("StatusBar", "SetValue", impl.Slider.SetValue)
method("StatusBar", "GetValue", impl.Slider.GetValue)
method("StatusBar", "SetStatusBarTexture", function(self, t) S[self].bar = t end)
method("StatusBar", "SetStatusBarColor", function() end)
method("StatusBar", "SetOrientation", impl.Slider.SetOrientation)
method("ScrollFrame", "SetScrollChild", function(self, child)
  if not S[child] then error("SetScrollChild: frame expected", 2) end
  S[self].scrollChild = child
end)
method("ScrollFrame", "GetScrollChild", function(self) return S[self].scrollChild end)
method("ScrollFrame", "SetVerticalScroll", function(self, v) S[self].vscroll = v end)
method("ScrollFrame", "GetVerticalScroll", function(self) return S[self].vscroll or 0 end)
method("ScrollFrame", "GetVerticalScrollRange", function() return 0 end)
method("ScrollFrame", "UpdateScrollChildRect", function() end)
method("Cooldown", "SetCooldown", function(self, start, duration) S[self].cooldown = { start, duration } end)
method("Cooldown", "Clear", function(self) S[self].cooldown = nil end)
method("Cooldown", "SetDrawEdge", function() end)
method("Cooldown", "SetHideCountdownNumbers", function() end)
method("Cooldown", "SetSwipeColor", function() end)

method("GameTooltip", "SetOwner", function(self, owner, anchor)
  if not S[owner] then error("GameTooltip:SetOwner(): owner must be a frame", 2) end
  S[self].owner = owner
  S[self].lines = {}
end)
method("GameTooltip", "GetOwner", function(self) return S[self].owner end)
method("GameTooltip", "IsOwned", function(self, f) return S[self].owner == f end)
method("GameTooltip", "ClearLines", function(self) S[self].lines = {} end)
method("GameTooltip", "SetText", function(self, text)
  S[self].lines = { textOf(text) }
end)
method("GameTooltip", "AddLine", function(self, text)
  S[self].lines = S[self].lines or {}
  table.insert(S[self].lines, textOf(text))
end)
method("GameTooltip", "AddDoubleLine", function(self, l, r)
  S[self].lines = S[self].lines or {}
  table.insert(S[self].lines, textOf(l) .. " | " .. textOf(r))
end)
method("GameTooltip", "NumLines", function(self) return #(S[self].lines or {}) end)
method("GameTooltip", "SetSpellByID", function(self, id)
  if type(id) ~= "number" then error("SetSpellByID: spellID number expected", 2) end
  S[self].lines = { "spell:" .. id }
end)
method("GameTooltip", "SetItemByID", function(self, id) S[self].lines = { "item:" .. tostring(id) } end)
method("GameTooltip", "SetHyperlink", function(self, link) S[self].lines = { tostring(link) } end)
method("GameTooltip", "SetMinimumWidth", function() end)
method("GameTooltip", "SetPadding", function() end)

method("Frame", "SetBackdrop", function(self, info)
  if info ~= nil and type(info) ~= "table" then error("SetBackdrop: table expected", 2) end
  S[self].backdrop = info
end)
method("Frame", "GetBackdrop", function(self) return S[self].backdrop end)
method("Frame", "SetBackdropColor", function() end)
method("Frame", "SetBackdropBorderColor", function() end)
method("Frame", "ApplyBackdrop", function() end)
method("Frame", "ClearBackdrop", function(self) S[self].backdrop = nil end)

method("MessageFrame", "AddMessage", function(self, text, r, g, b)
  if type(text) ~= "string" and type(text) ~= "number" then error("AddMessage: string expected", 2) end
  table.insert(M.log.chat, tostring(text))
end)
method("MessageFrame", "Clear", function() end)

local stubbedHits = {}

local function buildClass(kind, flavorWidgets)
  if classes[kind] then return classes[kind] end
  local real = set(flavorWidgets[kind] or {})
  local hset = set(handlers[kind] or {})
  local isa = { [kind] = true }
  local parents = M.data.parents[kind] or {}
  for p in pairs(parents) do isa[p] = true end
  local own = {}
  for _, k in ipairs({ "Region", "Texture", "FontString", "Frame", "Button", "CheckButton", "EditBox", "Slider",
    "StatusBar", "ScrollFrame", "Cooldown", "GameTooltip", "MessageFrame", "Minimap" }) do
    if isa[k] and impl[k] then for name, fn in pairs(impl[k]) do if own[name] == nil then own[name] = fn end end end
  end
  for name, fn in pairs(impl[kind] or {}) do own[name] = fn end
  local cls = { kind = kind, real = real, handlers = hset, isa = isa }
  cls.mt = {
    __index = function(obj, key)
      local s = S[obj]
      local fn = own[key]
      local isReal = real[key] or (s and s.mixins[key])
      if fn and isReal then
        if M.state.combat and PROTECTED_IN_COMBAT[key] and guarded(obj) then
          return function() block(obj, key) end
        end
        if M.state.combat and key == "SetAttribute" and s.protected then
          return function() block(obj, key) end
        end
        return fn
      end
      if isReal then
        return function()
          local id = kind .. ":" .. key
          if not stubbedHits[id] then
            stubbedHits[id] = true
            record("stubbed", { what = id, at = where() })
          end
        end
      end
      if type(key) == "string" and key:find("^%u") then
        local hint = ""
        for template, list in pairs(MIXINS) do
          for _, m in ipairs(list) do
            if m == key and template ~= kind then hint = " (it comes from " .. template .. ")" end
          end
        end
        local msg = string.format("%s:%s() is not a %s widget method in %s%s", kind, key, kind, M.flavor, hint)
        record("unknownMethods", { what = kind .. ":" .. key, at = where(), msg = msg })
        error("mock: " .. msg, 2)
      end
      return nil
    end,
  }
  classes[kind] = cls
  return cls
end

function M.stubObject(kind)
  return setmetatable({}, { __index = function(_, key)
    if type(key) == "string" and key:find("^%u") then return function() end end
  end })
end

local function attachTemplates(obj, kind, template)
  local s = S[obj]
  if not template then return end
  for name in template:gmatch("[^,%s]+") do
    local ttype = templates[name]
    if not ttype then
      local msg = string.format("CreateFrame: couldn't find inherited template %q in %s", name, M.flavor)
      record("unknownMethods", { what = "template:" .. name, at = where(), msg = msg })
      error("mock: " .. msg, 3)
    end
    if not classes[kind].isa[ttype] then
      record("warnings", { what = "template " .. name .. " is a " .. ttype .. ", frame is " .. kind, at = where() })
    end
    for _, m in ipairs(MIXINS[name] or {}) do s.mixins[m] = true end
    if isSecureTemplate(name) then
      s.protected = true
      markProtected(obj)
    end
    if name:find("ScrollFrame") then
      local bar = M.CreateFrame("Slider", s.name and (s.name .. "ScrollBar") or nil, obj)
      rawset(obj, "ScrollBar", bar)
    end
  end
end

function M.CreateFrame(kind, name, parent, template, id)
  if type(kind) ~= "string" then error("CreateFrame: frameType must be a string", 2) end
  local canonical = frameKinds[kind:lower()]
  if not canonical then error("CreateFrame: Unknown frame type '" .. kind .. "'", 2) end
  if name ~= nil and type(name) ~= "string" then error("CreateFrame: name must be a string or nil", 2) end
  if parent ~= nil and not S[parent] then error("CreateFrame: parent must be a frame", 2) end
  local obj = newObject(canonical)
  local s = S[obj]
  if name then
    name = name:gsub("%$parent", parent and S[parent].name or "")
    s.name = name
    rawset(M.G, name, obj)
  end
  if parent then obj:SetParent(parent) end
  if canonical == "Button" or canonical == "CheckButton" then s.text = "" end
  if id then s.id = id end
  attachTemplates(obj, canonical, template)
  table.insert(M.state.frames, obj)
  return obj
end

function M.fire(event, ...)
  local list = M.state.registry[event]
  if not list then return 0 end
  local copy = {}
  for i, f in ipairs(list) do copy[i] = f end
  for _, f in ipairs(copy) do
    if S[f].events[event] then runScript(f, "OnEvent", event, ...) end
  end
  return #copy
end

function M.hardware(fn, ...)
  local prev = M.state.hardware
  M.state.hardware = true
  local ok, err = pcall(fn, ...)
  M.state.hardware = prev
  if not ok then error(err, 0) end
end

function M.click(button, mouse, down, fromScript)
  mouse = mouse or "LeftButton"
  local s = S[button]
  if not s then error("mock.click: not a frame", 2) end
  if not s.enabled then return false end
  local run = function()
    runScript(button, "PreClick", mouse, down)
    runScript(button, "OnClick", mouse, down)
    if s.protected then
      local kind = s.attrs.type
      if kind == "spell" then
        record("casts", { spell = s.attrs.spell, button = s.name })
      elseif kind == "macro" then
        record("macros", { text = s.attrs.macrotext, button = s.name })
      elseif kind ~= nil then
        record("secureActions", { type = kind, button = s.name })
      end
    end
    runScript(button, "PostClick", mouse, down)
  end
  if fromScript then run() else M.hardware(run) end
  return true
end

function M.advance(seconds, step)
  step = step or 0.1
  local target = M.state.clock + seconds
  while true do
    local nextAt = target
    for _, t in ipairs(M.state.timers) do
      if not t.cancelled and t.at < nextAt then nextAt = t.at end
    end
    local dt = math.min(step, nextAt - M.state.clock)
    if dt < 0 then dt = 0 end
    M.state.clock = M.state.clock + dt
    for f in pairs(M.state.updaters) do
      if visible(f) then runScript(f, "OnUpdate", dt) end
    end
    local due = {}
    for i = #M.state.timers, 1, -1 do
      local t = M.state.timers[i]
      if t.cancelled then
        table.remove(M.state.timers, i)
      elseif t.at <= M.state.clock + 1e-9 then
        table.remove(M.state.timers, i)
        due[#due + 1] = t
      end
    end
    table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
    for _, t in ipairs(due) do
      safecall(t.fn, t.handle)
      if t.ticker and not t.cancelled then
        t.left = t.left and t.left - 1
        if not t.left or t.left > 0 then
          t.at = M.state.clock + t.interval
          M.state.seq = M.state.seq + 1
          t.seq = M.state.seq
          table.insert(M.state.timers, t)
        end
      end
    end
    if M.state.clock >= target - 1e-9 then break end
  end
end

local function schedule(seconds, fn, ticker, iterations)
  if type(seconds) ~= "number" then error("C_Timer: seconds must be a number", 3) end
  if type(fn) ~= "function" then error("C_Timer: callback must be a function", 3) end
  M.state.seq = M.state.seq + 1
  local t = { at = M.state.clock + seconds, fn = fn, seq = M.state.seq, ticker = ticker, interval = seconds,
    left = iterations }
  local handle = {
    Cancel = function() t.cancelled = true end,
    IsCancelled = function() return t.cancelled == true end,
  }
  t.handle = handle
  table.insert(M.state.timers, t)
  return handle
end

local function itemLink(id)
  return string.format("|cffffffff|Hitem:%d::::::::60:::::::::|h[%s]|h|r", id, M.state.itemNames[id] or ("Item" .. id))
end

local function bagSlot(bag, slot)
  local b = M.state.bags[bag]
  return b and slot >= 1 and slot <= b.size and b.slots[slot] or nil
end

local function countItem(id)
  local total = 0
  for _, b in pairs(M.state.bags) do
    for _, it in pairs(b.slots) do if it.itemID == id then total = total + it.count end end
  end
  return total
end

local function unit(u)
  if type(u) ~= "string" then return nil end
  u = u:lower()
  if u == "npc" then
    local partner = M.state.trade.partner
    return partner and M.state.players[partner]
  end
  if u == "target" then return M.state.target and M.state.players[M.state.target] end
  if u == "player" then return M.state.players[M.state.player] end
  local idx = u:match("^party(%d)$") or u:match("^raid(%d+)$")
  if idx then
    local name = M.state.group[tonumber(idx)]
    return name and M.state.players[name]
  end
  return M.state.players[u] or M.state.players[u:sub(1, 1):upper() .. u:sub(2)]
end

local function spellRecord(spell)
  if type(spell) == "number" then return M.state.spells[spell] end
  if type(spell) == "string" then
    for id, rec in pairs(M.state.spells) do
      if rec.name:lower() == spell:lower() then return rec, id end
    end
  end
end

local G = {}

G.CreateFrame = M.CreateFrame
G.GetTime = function() return M.state.clock end
G.time = function(t) if t then return os.time(t) end return M.state.epoch + math.floor(M.state.clock) end
G.date = function(fmt, t) return os.date(fmt, t or (M.state.epoch + math.floor(M.state.clock))) end
G.GetLocale = function() return "enUS" end
G.GetBuildInfo = function()
  if M.flavor == "forever" then return "1.60.1", "70938", "Nov 1 2026", 16001 end
  return "1.15.8", "63829", "Oct 1 2026", 11508
end
G.InCombatLockdown = function() return M.state.combat end
G.UnitAffectingCombat = function(u) return u == "player" and M.state.combat or false end
G.IsLoggedIn = function() return M.state.loggedIn end
G.geterrorhandler = function() return M.state.errorHandler end
G.seterrorhandler = function(fn) M.state.errorHandler = fn end
G.securecall = function(fn, ...)
  if type(fn) == "string" then fn = M.G[fn] end
  return fn(...)
end
G.issecretvalue = function(v) return M.state.secrets[v] == true end
G.hooksecurefunc = function(tbl, name, hook)
  if type(tbl) == "string" then tbl, name, hook = M.G, tbl, name end
  local orig = tbl[name]
  if type(orig) ~= "function" then error("hooksecurefunc(): " .. tostring(name) .. " is not a function", 2) end
  tbl[name] = function(...)
    local r = { orig(...) }
    hook(...)
    return unpack(r)
  end
end
G.debugstack = function() return debug.traceback() end
G.debugprofilestop = function() return M.state.clock * 1000 end

G.UnitName = function(u)
  local p = unit(u)
  if not p then return nil end
  return p.name, p.realm
end
G.UnitNameUnmodified = G.UnitName
G.UnitFullName = function(u)
  local p = unit(u)
  if not p then return nil end
  return p.name, p.realm or M.state.realm
end
G.UnitExists = function(u) return unit(u) ~= nil end
G.UnitIsPlayer = function(u) return unit(u) ~= nil end
G.UnitIsUnit = function(a, b) local pa, pb = unit(a), unit(b) return pa ~= nil and pa == pb end
G.UnitGUID = function(u) local p = unit(u) return p and p.guid end
G.UnitClass = function(u)
  local p = unit(u)
  if not p then return nil end
  return p.className or p.class, p.class, p.classID or 8
end
G.UnitRace = function(u)
  local p = unit(u)
  if not p then return nil end
  return p.race, p.race, 8
end
G.UnitLevel = function(u) local p = unit(u) return p and p.level or 0 end
G.UnitFactionGroup = function(u)
  local p = unit(u)
  if not p then return nil end
  return p.faction, p.faction
end
G.UnitPower = function(u, kind)
  local p = unit(u)
  if not p then return 0 end
  if kind ~= nil and kind ~= 0 then return 0 end
  return p.mana or 0
end
G.UnitPowerMax = function(u, kind)
  local p = unit(u)
  if not p then return 0 end
  if kind ~= nil and kind ~= 0 then return 0 end
  return p.manaMax or 0
end
G.UnitIsGroupLeader = function(u)
  if u == "player" then return #M.state.group == 0 or M.state.leader end
  return false
end
G.UnitIsConnected = function(u) return unit(u) ~= nil end
G.UnitInParty = function(u) local p = unit(u) return p ~= nil and u ~= "player" end
G.UnitTokenFromGUID = function(guid)
  for _, p in pairs(M.state.players) do
    if p.guid == guid and p.nearby then
      if p.name == M.state.player then return "player" end
      for i, n in ipairs(M.state.group) do if n == p.name then return "party" .. i end end
      return "nameplate1"
    end
  end
  return nil
end
G.GetPlayerInfoByGUID = function(guid)
  for _, p in pairs(M.state.players) do
    if p.guid == guid then return p.className or p.class, p.class, p.race, p.race, 2, p.name, p.realm end
  end
  return nil
end
G.GetNormalizedRealmName = function() return M.state.realm end
G.GetRealmName = function() return M.state.realm end
G.IsInGroup = function() return #M.state.group > 0 end
G.IsInGuild = function() return M.state.guild == true end
G.IsInRaid = function() return M.state.raid == true end
G.GetNumGroupMembers = function() return #M.state.group > 0 and #M.state.group + 1 or 0 end
G.GetNumSubgroupMembers = function() return #M.state.group end
G.GetMoney = function() return M.state.money end
G.GetRealZoneText = function() return M.state.zone end
G.GetZoneText = function() return M.state.zone end
G.GetSubZoneText = function() return "" end
G.IsInInstance = function() return false, "none" end

G.IsShiftKeyDown = function() return M.state.modifiers.shift end
G.IsControlKeyDown = function() return M.state.modifiers.ctrl end
G.IsAltKeyDown = function() return M.state.modifiers.alt end
G.IsModifierKeyDown = function() return M.state.modifiers.shift or M.state.modifiers.ctrl or M.state.modifiers.alt end
G.IsMouseButtonDown = function() return false end
G.GetCursorPosition = function() return 512, 384 end
G.GetBindingKey = function(name) return M.state.bindings[name] end
G.GetCVar = function(name) return M.state.cvars[name] end
G.GetCVarBool = function(name)
  local v = M.state.cvars[name]
  if v == nil then return nil end
  return v == "1"
end
G.SetCVar = function(name, value)
  M.state.cvars[name] = tostring(value == true and 1 or value == false and 0 or value)
  return true
end
G.PlaySound = function(kit, channel)
  if type(kit) ~= "number" then error("PlaySound: soundKitID must be a number", 2) end
  table.insert(M.log.sounds, { kit = kit, channel = channel })
  return true, 1
end
G.PlaySoundFile = function(file, channel) table.insert(M.log.sounds, { file = file, channel = channel }) return true, 1 end
G.UIFrameFadeIn = function(frame, t, from, to) frame:SetAlpha(to or 1) frame:Show() end
G.UIFrameFadeOut = function(frame, t, from, to) frame:SetAlpha(to or 0) end
G.Ambiguate = function(name) return (name:gsub("%-.*$", "")) end

G.GetChannelList = function()
  local out = {}
  for _, c in ipairs(M.state.channels) do
    out[#out + 1] = c.id
    out[#out + 1] = c.name
    out[#out + 1] = false
  end
  return unpack(out)
end
G.GetChannelName = function(key)
  for _, c in ipairs(M.state.channels) do
    if c.id == key or (type(key) == "string" and c.name:lower() == key:lower()) then return c.id, c.name, 0, false end
  end
  return 0, nil, 0, false
end

local function sendChat(msg, chatType, lang, target)
  if type(msg) ~= "string" then error("SendChatMessage: message must be a string", 2) end
  chatType = chatType and chatType:upper() or "SAY"
  if not CHAT_TYPES[chatType] then error("SendChatMessage: invalid chatType " .. tostring(chatType), 2) end
  local entry = { text = msg, type = chatType, target = target, hardware = M.state.hardware, at = where() }
  if #msg > 255 then
    record("blocked", { what = "SendChatMessage", at = entry.at, reason = "message longer than 255 bytes" })
  end
  if HARDWARE_CHAT[chatType] and not M.state.hardware then
    record("blocked", { what = "SendChatMessage(" .. chatType .. ")", at = entry.at,
      reason = "public chat needs a hardware event" })
    error("ADDON_ACTION_BLOCKED: SendChatMessage(" .. chatType .. ") outside a hardware event", 2)
  end
  if chatType == "WHISPER" and (type(target) ~= "string" or target == "") then
    error("SendChatMessage: WHISPER needs a target name", 2)
  end
  if chatType == "CHANNEL" then
    local id = tonumber(target)
    local found
    for _, c in ipairs(M.state.channels) do if c.id == id then found = true end end
    if not found then error("SendChatMessage: not in channel " .. tostring(target), 2) end
  end
  table.insert(M.log.sent, entry)
end

local C = {}
local ADDON_CHANNELS = set({ "PARTY", "RAID", "GUILD", "OFFICER", "WHISPER", "CHANNEL", "INSTANCE_CHAT" })
C.C_ChatInfo = {
  SendChatMessage = sendChat,
  RegisterAddonMessagePrefix = function(prefix)
    if type(prefix) ~= "string" or #prefix == 0 or #prefix > 16 then return 1 end
    M.state.prefixes[prefix] = true
    return 0
  end,
  IsAddonMessagePrefixRegistered = function(prefix) return M.state.prefixes[prefix] == true end,
  SendAddonMessage = function(prefix, msg, chatType, target)
    if type(prefix) ~= "string" or #prefix > 16 then error("SendAddonMessage: bad prefix", 2) end
    if type(msg) ~= "string" then error("SendAddonMessage: message must be a string", 2) end
    if #msg > 255 then error("SendAddonMessage: message longer than 255 bytes", 2) end
    chatType = chatType or "PARTY"
    if not ADDON_CHANNELS[chatType] then error("SendAddonMessage: invalid chatType " .. tostring(chatType), 2) end
    if chatType == "GUILD" and not M.state.guild then return 10 end
    if (chatType == "PARTY" or chatType == "RAID") and #M.state.group == 0 then return 5 end
    table.insert(M.log.addon, { prefix = prefix, text = msg, type = chatType, target = target, at = where() })
    return 0
  end,
}
C.C_Timer = {
  After = function(s, fn) schedule(s, fn) end,
  NewTimer = function(s, fn) return schedule(s, fn) end,
  NewTicker = function(s, fn, n) return schedule(s, fn, true, n) end,
}
C.C_PartyInfo = {
  InviteUnit = function(name)
    if type(name) ~= "string" or name == "" then error("InviteUnit: name expected", 2) end
    table.insert(M.log.invites, { name = name, hardware = M.state.hardware, at = where() })
  end,
  UninviteUnit = function(name) table.insert(M.log.uninvites, { name = name, at = where() }) end,
  LeaveParty = function() M.state.group = {} end,
  ConvertToRaid = function() M.state.raid = true end,
}
C.C_Container = {
  GetItemCooldown = function(id)
    local cd = M.state.itemCooldowns and M.state.itemCooldowns[id]
    return cd and cd[1] or 0, cd and cd[2] or 0, true
  end,
  GetContainerNumSlots = function(bag) local b = M.state.bags[bag] return b and b.size or 0 end,
  GetContainerItemInfo = function(bag, slot)
    local it = bagSlot(bag, slot)
    if not it then return nil end
    return { itemID = it.itemID, stackCount = it.count, isLocked = it.locked == true, iconFileID = 134400,
      hyperlink = itemLink(it.itemID), quality = 1, isReadable = false, hasLoot = false, isFiltered = false,
      hasNoValue = true, isBound = false, itemName = M.state.itemNames[it.itemID] }
  end,
  GetContainerItemID = function(bag, slot) local it = bagSlot(bag, slot) return it and it.itemID end,
  GetContainerItemLink = function(bag, slot) local it = bagSlot(bag, slot) return it and itemLink(it.itemID) end,
  PickupContainerItem = function(bag, slot)
    local cursor = M.state.cursor
    local it = bagSlot(bag, slot)
    table.insert(M.log.pickups, { bag = bag, slot = slot, at = where() })
    if cursor then
      if it then return end
      M.state.bags[bag].slots[slot] = { itemID = cursor.itemID, count = cursor.count }
      if cursor.from then
        local src = bagSlot(cursor.from[1], cursor.from[2])
        if src then
          src.locked = nil
          src.count = src.count - cursor.count
          if src.count <= 0 then M.state.bags[cursor.from[1]].slots[cursor.from[2]] = nil end
        end
      end
      M.state.cursor = nil
      return
    end
    if it and not it.locked then
      it.locked = true
      M.state.cursor = { itemID = it.itemID, count = it.count, from = { bag, slot } }
    end
  end,
  SplitContainerItem = function(bag, slot, count)
    local it = bagSlot(bag, slot)
    if not it or M.state.cursor or count >= it.count then return end
    it.locked = true
    M.state.cursor = { itemID = it.itemID, count = count, from = { bag, slot } }
  end,
}
C.C_Item = {
  GetItemCount = function(id) return countItem(id) end,
  GetItemNameByID = function(id) return M.state.itemNames[id] end,
  GetItemIconByID = function() return 134400 end,
  RequestLoadItemDataByID = function() end,
  GetItemInfo = function(id)
    local name = M.state.itemNames[id]
    if name then return name, itemLink(id), 1, 1, 1, "Consumable", "Food & Drink", 20, "", 134400, 0 end
  end,
}
C.C_Spell = {
  GetSpellInfo = function(spell)
    local rec, id = spellRecord(spell)
    if not rec then return nil end
    id = id or spell
    return { name = rec.name, iconID = rec.icon or 136000, originalIconID = rec.icon or 136000, spellID = id,
      castTime = 10000, minRange = 0, maxRange = 0 }
  end,
  IsSpellUsable = function(spell)
    local rec = spellRecord(spell)
    if not rec or not M.state.known[spell] then return false, false end
    return true, false
  end,
  GetSpellCooldown = function(spell)
    local cd = M.state.cooldowns[spell]
    return { startTime = cd and cd[1] or 0, duration = cd and cd[2] or 0, isEnabled = true, modRate = 1 }
  end,
  GetSpellName = function(spell) local rec = spellRecord(spell) return rec and rec.name end,
}
C.C_SpellBook = {
  IsSpellKnown = function(id) return M.state.known[id] == true end,
  IsSpellKnownOrInSpellBook = function(id) return M.state.known[id] == true end,
}
C.C_UnitAuras = {
  GetAuraDataBySpellName = function(u, name)
    if u ~= "player" then return nil end
    for _, a in ipairs(M.state.auras) do if a.name == name then return a end end
    return nil
  end,
}
C.C_MerchantFrame = {
  GetItemInfo = function(i)
    local m = M.state.merchant[i]
    if not m then return nil end
    return { name = M.state.itemNames[m.itemID], texture = 134400, price = m.price, stackCount = 1, numAvailable = -1,
      isPurchasable = true, isUsable = true, hasExtendedCost = false }
  end,
}
C.C_AddOns = {
  GetAddOnMetadata = function(addon, field) return M.state.metadata[field] end,
  IsAddOnLoaded = function(name) return name == M.addonName end,
}
local settingsCategories = {}
G.Settings = {
  RegisterCanvasLayoutCategory = function(frame, name)
    if not S[frame] then error("Settings.RegisterCanvasLayoutCategory: frame expected", 2) end
    if type(name) ~= "string" then error("Settings.RegisterCanvasLayoutCategory: name expected", 2) end
    local cat = { ID = #settingsCategories + 1, name = name, frame = frame }
    function cat:GetID() return self.ID end
    function cat:GetName() return self.name end
    return cat
  end,
  RegisterVerticalLayoutCategory = function(name)
    local cat = { ID = #settingsCategories + 1, name = name }
    function cat:GetID() return self.ID end
    return cat
  end,
  RegisterAddOnCategory = function(cat)
    if type(cat) ~= "table" or not cat.ID then error("Settings.RegisterAddOnCategory: category expected", 2) end
    table.insert(settingsCategories, cat)
  end,
  OpenToCategory = function(id)
    for _, cat in ipairs(settingsCategories) do
      if cat.ID == id then
        M.state.openedSettings = cat
        if cat.frame then cat.frame:Show() end
        return true
      end
    end
    record("warnings", { what = "Settings.OpenToCategory(" .. tostring(id) .. ") unknown category", at = where() })
  end,
}
M.settingsCategories = settingsCategories
G.HideUIPanel = function(f) if f then f:Hide() end end
G.ShowUIPanel = function(f) if f then f:Show() end end

C.C_ClassColor = {
  GetClassColor = function(class) return M.globals.RAID_CLASS_COLORS[class] end,
}

G.GetTargetTradeMoney = function() return M.state.trade.targetMoney end
G.GetPlayerTradeMoney = function() return M.state.trade.playerMoney end
G.SetTradeMoney = function(v) M.state.trade.playerMoney = v end
G.GetTradePlayerItemInfo = function(i)
  local it = M.state.trade.player[i]
  if not it then return nil, nil, 0 end
  return M.state.itemNames[it.itemID], 134400, it.count, 1, true, nil
end
G.GetTradePlayerItemLink = function(i)
  local it = M.state.trade.player[i]
  return it and itemLink(it.itemID) or nil
end
G.GetTradeTargetItemInfo = function(i)
  local it = M.state.trade.target[i]
  if not it then return nil, nil, 0 end
  return M.state.itemNames[it.itemID], 134400, it.count, 1, true, nil
end
G.ClickTradeButton = function(slot)
  if type(slot) ~= "number" or slot < 1 or slot > 7 then error("ClickTradeButton: slot 1-7 expected", 2) end
  if not M.state.trade.open then return end
  local c = M.state.cursor
  if c then
    M.state.trade.player[slot] = { itemID = c.itemID, count = c.count, from = c.from }
    M.state.cursor = nil
    M.fire("TRADE_PLAYER_ITEM_CHANGED", slot)
  end
end
G.AcceptTrade = function()
  record("blocked", { what = "AcceptTrade", at = where(), reason = "protected, needs a hardware event" })
  if not M.state.hardware then error("ADDON_ACTION_FORBIDDEN: AcceptTrade", 2) end
end
G.CancelTrade = function() M.state.trade.open = false end
G.InitiateTrade = function(u)
  table.insert(M.log.trades, { unit = u, at = where() })
end
G.GetCursorInfo = function()
  local c = M.state.cursor
  if not c then return nil end
  return "item", c.itemID, itemLink(c.itemID)
end
G.CursorHasItem = function() return M.state.cursor ~= nil end
G.ClearCursor = function()
  local c = M.state.cursor
  if c and c.from then
    local src = bagSlot(c.from[1], c.from[2])
    if src then src.locked = nil end
  end
  M.state.cursor = nil
end
G.GetMerchantNumItems = function() return #M.state.merchant end
G.GetMerchantItemLink = function(i) local m = M.state.merchant[i] return m and itemLink(m.itemID) end
G.GetMerchantItemID = function(i) local m = M.state.merchant[i] return m and m.itemID end
G.GetMerchantItemInfo = function(i)
  local m = M.state.merchant[i]
  if not m then return nil end
  return M.state.itemNames[m.itemID], 134400, m.price, 1, -1, true, true, false, nil
end
G.BuyMerchantItem = function(i, qty)
  table.insert(M.log.buys, { index = i, qty = qty, hardware = M.state.hardware, at = where() })
end
G.GetSpellInfo = function(spell)
  local rec, id = spellRecord(spell)
  if not rec then return nil end
  return rec.name, nil, rec.icon or 136000, 10000, 0, 0, id or spell, rec.icon or 136000
end
G.IsUsableSpell = function(spell)
  local rec = spellRecord(spell)
  if not rec then return false, false end
  return true, false
end
G.GetItemCount = function(id) return countItem(id) end
G.GetItemIcon = function() return 134400 end
G.IsSpellKnown = function(id) return M.state.known[id] == true end
G.IsPlayerSpell = function(id) return M.state.known[id] == true end
G.SendChatMessage = sendChat
G.UninviteUnit = C.C_PartyInfo.UninviteUnit
G.InviteUnit = C.C_PartyInfo.InviteUnit

G.strsplit = function(delim, str, pieces)
  local out = {}
  local start = 1
  str = str or ""
  while true do
    if pieces and #out == pieces - 1 then out[#out + 1] = str:sub(start) break end
    local s, e = str:find("[" .. delim:gsub("%p", "%%%0") .. "]", start)
    if not s then out[#out + 1] = str:sub(start) break end
    out[#out + 1] = str:sub(start, s - 1)
    start = e + 1
  end
  return unpack(out)
end
G.strsplittable = function(delim, str, pieces) return { G.strsplit(delim, str, pieces) } end
G.strtrim = function(s, chars)
  if chars then
    local cls = "[" .. chars:gsub("%p", "%%%0") .. "]"
    return (s:gsub("^" .. cls .. "+", ""):gsub(cls .. "+$", ""))
  end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
G.strjoin = function(delim, ...) return table.concat({ ... }, delim) end
G.strconcat = function(...) return table.concat({ ... }) end
G.strlen = string.len
G.strlower = string.lower
G.strupper = string.upper
G.strfind = string.find
G.strmatch = string.match
G.strsub = string.sub
G.strrep = string.rep
G.gsub = string.gsub
G.format = string.format
G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
G.tinsert = table.insert
G.tremove = table.remove
G.tContains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
G.CopyTable = function(t)
  local function copy(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = copy(x) end return o end
  return copy(t)
end
G.Mixin = function(obj, ...)
  for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do obj[k] = v end end
  return obj
end
G.CreateFromMixins = function(...) return G.Mixin({}, ...) end
G.CreateColor = function(r, g, b, a)
  local c = { r = r, g = g, b = b, a = a or 1 }
  function c:GetRGB() return self.r, self.g, self.b end
  function c:GetRGBA() return self.r, self.g, self.b, self.a end
  function c:GenerateHexColor()
    return string.format("ff%02x%02x%02x", self.r * 255, self.g * 255, self.b * 255)
  end
  function c:WrapTextInColorCode(text) return "|c" .. self:GenerateHexColor() .. text .. "|r" end
  return c
end
G.mod = math.fmod
G.floor = math.floor
G.ceil = math.ceil
G.abs = math.abs
G.max = math.max
G.min = math.min
G.random = math.random
G.sqrt = math.sqrt

local function namesOf(list)
  local out = {}
  for _, n in ipairs(list) do out[n] = true end
  return out
end

local function loadData()
  if M.data then return end
  local raw = dofile(here .. "/api_data.lua")
  local dep = dofile(here .. "/deprecated.lua")
  local ui = dofile(here .. "/ui_globals.lua")
  M.data = { raw = raw, dep = {}, ui = {}, parents = {} }
  for flavor, list in pairs(dep) do M.data.dep[flavor] = namesOf(list) end
  for flavor, list in pairs(ui) do M.data.ui[flavor] = namesOf(list) end
end

local function computeParents(flavor)
  local W = M.data.raw[flavor].widgets
  local inherits = {
    Frame = { "ScriptRegion" }, Button = { "Frame" }, CheckButton = { "Button" }, EditBox = { "Frame" },
    ScrollFrame = { "Frame" }, Slider = { "Frame" }, StatusBar = { "Frame" }, GameTooltip = { "Frame" },
    Cooldown = { "Frame" }, Minimap = { "Frame" }, MessageFrame = { "Frame" }, Model = { "Frame" },
    ColorSelect = { "Frame" }, SimpleHTML = { "Frame" }, Browser = { "Frame" }, ModelScene = { "Frame" },
    PlayerModel = { "Model" }, DressUpModel = { "PlayerModel" }, CinematicModel = { "PlayerModel" },
    TabardModel = { "PlayerModel" }, MovieFrame = { "Frame" }, OffScreenFrame = { "Frame" },
    FogOfWarFrame = { "Frame" }, UnitPositionFrame = { "Frame" }, Checkout = { "Frame" },
    Texture = { "Region" }, FontString = { "Region" }, Region = {},
  }
  local parents = {}
  for kind in pairs(W) do
    local acc, stack = {}, { kind }
    while #stack > 0 do
      local k = table.remove(stack)
      for _, p in ipairs(inherits[k] or {}) do
        if not acc[p] then acc[p] = true stack[#stack + 1] = p end
      end
    end
    parents[kind] = acc
  end
  return parents
end

function M.setup(opts)
  opts = opts or {}
  loadData()
  M.flavor = opts.flavor or "classic_era"
  M.addonName = opts.addon or "Arcana"
  local raw = M.data.raw[M.flavor]
  if not raw then error("mock: unknown flavor " .. tostring(M.flavor)) end
  M.data.parents = computeParents(M.flavor)
  widgets = raw.widgets
  handlers = raw.handlers
  events = namesOf(raw.events)
  templates = raw.templates
  deprecated = M.data.dep[M.flavor]
  uiNames = M.data.ui[M.flavor]
  api = namesOf(raw.globals)
  classes = {}
  frameKinds = {}
  for kind in pairs(widgets) do
    local p = M.data.parents[kind]
    if kind == "Frame" or (p and p.Frame) then frameKinds[kind:lower()] = kind end
  end
  for kind in pairs(widgets) do buildClass(kind, widgets) end
  classes.Region = classes.Region or buildClass("Region", widgets)

  M.state = {
    clock = 1000, epoch = 1798675200, seq = 0, combat = false, hardware = false, loggedIn = false,
    timers = {}, registry = {}, updaters = {}, frames = {}, focus = nil,
    player = "Arcanist", realm = "Realm", zone = "Orgrimmar", money = 1000000, leader = true, raid = false,
    players = {}, group = {}, target = nil, known = {}, spells = {}, cooldowns = {}, auras = {}, itemNames = {},
    bags = {}, cursor = nil, merchant = {}, channels = {}, bindings = {}, secrets = setmetatable({}, { __mode = "k" }),
    modifiers = { shift = false, ctrl = false, alt = false }, metadata = {},
    trade = { open = false, partner = nil, targetMoney = 0, playerMoney = 0, player = {}, target = {} },
    cvars = { ActionButtonUseKeyDown = "1", loadDeprecationFallbacks = "1" },
  }
  M.log = { errors = {}, blocked = {}, stubbed = {}, unknownMethods = {}, warnings = {}, sent = {}, invites = {},
    uninvites = {}, chat = {}, sounds = {}, casts = {}, macros = {}, secureActions = {}, pickups = {}, trades = {},
    buys = {}, badEvents = {}, nilGlobals = {}, newGlobals = {}, unrealGlobals = {}, addon = {} }
  M.state.prefixes = {}
  stubbedHits = {}
  M.state.errorHandler = function(err)
    table.insert(M.log.errors, tostring(err))
  end
  M.state.players[M.state.player] = { name = M.state.player, class = "MAGE", className = "Mage", race = "Troll",
    level = 60, faction = "Horde", guid = "Player-1-00000001", mana = 4000, manaMax = 5000 }

  local env = {}
  for _, name in ipairs(raw.lua) do
    local lib, fname = name:match("^([%a_]+)%.([%w_]+)$")
    if lib then
      local src = _G[lib]
      if type(src) == "table" and src[fname] ~= nil then
        env[lib] = env[lib] or {}
        env[lib][fname] = src[fname]
      end
    elseif _G[name] ~= nil then
      env[name] = _G[name]
    elseif G[name] ~= nil then
      env[name] = G[name]
    end
  end
  env.date = G.date
  env.time = G.time
  M.lua = env
  fnames = namesOf(raw.functions)
  M.globals = {}

  local function allowed(name)
    if api[name] or uiNames[name] then return true end
    if deprecated[name] and M.state.cvars.loadDeprecationFallbacks == "1" then return true end
    return false
  end
  M.allowed = allowed

  local refused = {}
  for name, fn in pairs(G) do
    if allowed(name) or name == "CreateFrame" then
      M.globals[name] = fn
    else
      refused[#refused + 1] = name
    end
  end
  for ns, tbl in pairs(C) do
    local out = {}
    for name, fn in pairs(tbl) do
      if allowed(ns .. "." .. name) then out[name] = fn else refused[#refused + 1] = ns .. "." .. name end
    end
    local nsname = ns
    M.globals[ns] = setmetatable(out, { __index = function(_, key)
      local full = nsname .. "." .. tostring(key)
      if api[full] then
        local id = full
        return function()
          if not stubbedHits[id] then
            stubbedHits[id] = true
            record("stubbed", { what = id, at = where() })
          end
        end
      end
      record("nilGlobals", { name = full, at = where(), real = false })
      return nil
    end })
  end
  M.refused = refused

  local strings = dofile(here .. "/strings_" .. M.flavor .. ".lua")
  for k, v in pairs(strings) do M.globals[k] = v end
  local enumEnv = {}
  local enumChunk = assert(loadfile(here .. "/enum_" .. M.flavor .. ".lua"))
  setfenv(enumChunk, enumEnv)
  enumChunk()
  for k, v in pairs(enumEnv) do M.globals[k] = v end

  M.globals.WOW_PROJECT_MAINLINE = 1
  M.globals.WOW_PROJECT_CLASSIC = 2
  if M.flavor == "forever" then
    M.globals.WOW_PROJECT_CAMELOT = 18
    M.globals.WOW_PROJECT_ID = 18
  else
    M.globals.WOW_PROJECT_ID = 2
  end
  M.globals.MAX_PARTY_MEMBERS = 4
  M.globals.MAX_RAID_MEMBERS = 40
  M.globals.SOUNDKIT = { TELL_MESSAGE = 3081, IG_MAINMENU_OPEN = 850, IG_MAINMENU_CLOSE = 851,
    IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857, U_CHAT_SCROLL_BUTTON = 1115,
    RAID_WARNING = 8959, READY_CHECK = 8960, LOOT_WINDOW_COIN_SOUND = 120, IG_CHARACTER_INFO_TAB = 841 }
  local colors = {
    HUNTER = { 0.67, 0.83, 0.45 }, WARLOCK = { 0.53, 0.53, 0.93 }, PRIEST = { 1, 1, 1 }, PALADIN = { 0.96, 0.55, 0.73 },
    MAGE = { 0.25, 0.78, 0.92 }, ROGUE = { 1, 0.96, 0.41 }, DRUID = { 1, 0.49, 0.04 }, SHAMAN = { 0, 0.44, 0.87 },
    WARRIOR = { 0.78, 0.61, 0.43 },
  }
  M.globals.RAID_CLASS_COLORS = {}
  for k, c in pairs(colors) do M.globals.RAID_CLASS_COLORS[k] = G.CreateColor(c[1], c[2], c[3]) end
  M.globals.SlashCmdList = {}
  M.globals.UISpecialFrames = {}
  M.globals.hash_SlashCmdList = {}

  local proxy = {}
  for k, v in pairs(env) do proxy[k] = v end
  for k, v in pairs(M.globals) do proxy[k] = v end
  proxy._G = proxy
  M.G = proxy
  setmetatable(proxy, {
    __index = function(_, key)
      if type(key) ~= "string" then return nil end
      local real = allowed(key)
      if fnames[key] or (deprecated[key] and real) then
        local id = key
        return function()
          if not stubbedHits[id] then
            stubbedHits[id] = true
            record("stubbed", { what = id, at = where() })
          end
        end
      end
      record("nilGlobals", { name = key, at = where(), real = real })
      return nil
    end,
    __newindex = function(t, key, value)
      record("newGlobals", { name = key, at = where() })
      rawset(t, key, value)
    end,
  })

  local ui = M.CreateFrame("Frame", "UIParent")
  S[ui].width, S[ui].height = 1024, 768
  M.CreateFrame("Frame", "WorldFrame")
  local minimapKind = frameKinds.minimap and "Minimap" or "Frame"
  local mm = M.CreateFrame(minimapKind, "Minimap", ui)
  S[mm].width, S[mm].height = 140, 140
  for _, tipName in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
    local tip = M.CreateFrame("GameTooltip", tipName, ui)
    S[tip].shown = false
    for _, m in ipairs(MIXINS.GameTooltip) do S[tip].mixins[m] = true end
  end
  local chat = M.CreateFrame("MessageFrame", "ChatFrame1", ui)
  rawset(proxy, "DEFAULT_CHAT_FRAME", chat)
  local merchant = M.CreateFrame("Frame", "MerchantFrame", ui)
  S[merchant].shown = false
  local tradeFrame = M.CreateFrame("Frame", "TradeFrame", ui)
  S[tradeFrame].shown = false
  local recipient = tradeFrame:CreateFontString("TradeFrameRecipientNameText", "ARTWORK")
  M.tradeRecipient = recipient
  M.CreateFrame("MessageFrame", "UIErrorsFrame", ui)
  local panel = M.CreateFrame("Frame", "SettingsPanel", ui)
  S[panel].shown = false
  for i = #settingsCategories, 1, -1 do settingsCategories[i] = nil end

  M.log.nilGlobals = {}
  M.log.newGlobals = {}
  return proxy
end

function M.S(obj) return S[obj] end

function M.addPlayer(p)
  p.guid = p.guid or ("Player-1-" .. string.format("%08X", #M.state.frames + math.random(1, 1e6)))
  p.level = p.level or 60
  p.manaMax = p.manaMax or 0
  M.state.players[p.name] = p
  return p
end

function M.setGroup(names)
  M.state.group = names
end

function M.addBagItem(bag, slot, itemID, count)
  M.state.bags[bag] = M.state.bags[bag] or { size = 16, slots = {} }
  M.state.bags[bag].slots[slot] = { itemID = itemID, count = count }
end

function M.learn(id, name, icon)
  M.state.spells[id] = { name = name, icon = icon }
  M.state.known[id] = true
end

function M.spell(id, name)
  M.state.spells[id] = { name = name }
end

function M.setCombat(on)
  M.state.combat = on and true or false
  if on then M.fire("PLAYER_REGEN_DISABLED") else M.fire("PLAYER_REGEN_ENABLED") end
end

function M.openTrade(partner)
  local t = M.state.trade
  t.open, t.partner, t.targetMoney, t.playerMoney, t.player, t.target = true, partner, 0, 0, {}, {}
  M.tradeRecipient:SetText(partner)
  M.fire("TRADE_SHOW")
end

function M.completeTrade()
  local t = M.state.trade
  M.state.money = M.state.money + t.targetMoney - t.playerMoney
  for _, it in pairs(t.player) do
    if it.from then
      local src = bagSlot(it.from[1], it.from[2])
      if src then
        src.locked = nil
        src.count = src.count - it.count
        if src.count <= 0 then M.state.bags[it.from[1]].slots[it.from[2]] = nil end
      end
    end
  end
  t.open = false
  M.fire("UI_INFO_MESSAGE", 0, M.G.ERR_TRADE_COMPLETE)
  M.fire("TRADE_CLOSED")
  M.fire("PLAYER_MONEY")
  t.partner = nil
end

function M.slash(line)
  local cmd, rest = line:match("^(/%S+)%s*(.-)$")
  cmd = cmd and cmd:lower()
  for key, fn in pairs(M.G.SlashCmdList) do
    local i = 1
    while true do
      local alias = rawget(M.G, "SLASH_" .. key .. i)
      if not alias then break end
      if alias:lower() == cmd then
        local ok = M.hardwareCall(fn, rest, M.G.DEFAULT_CHAT_FRAME)
        return true, ok
      end
      i = i + 1
    end
  end
  return false
end

function M.hardwareCall(fn, ...)
  local prev = M.state.hardware
  M.state.hardware = true
  local ok = safecall(fn, ...)
  M.state.hardware = prev
  return ok
end

M.safecall = safecall

function M.readToc(root, tocName)
  local path = root .. "/" .. tocName
  local f = io.open(path)
  if not f then return nil, "missing " .. path end
  local files, meta = {}, {}
  for line in f:lines() do
    line = line:gsub("\r$", "")
    local k, v = line:match("^##%s*([%w%-_]+)%s*:%s*(.-)%s*$")
    if k then
      meta[k] = v
    elseif not line:find("^#") and line:find("%S") then
      local file = line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/")
      files[#files + 1] = file
    end
  end
  f:close()
  return files, meta
end

function M.loadToc(root, tocName, ns, override)
  local files, meta = M.readToc(root, tocName)
  if not files then return nil, meta end
  files = override or files
  M.state.metadata = meta
  local results = {}
  for _, file in ipairs(files) do
    local full = root .. "/" .. file
    local entry = { file = file }
    if file:lower():find("%.xml$") then
      entry.skipped = "xml"
    else
      local chunk, err = loadfile(full)
      if not chunk then
        entry.error = err
      else
        setfenv(chunk, M.G)
        local ok, perr = xpcall(function() chunk(M.addonName, ns) end, function(e) return debug.traceback(tostring(e), 2) end)
        if not ok then entry.error = perr end
      end
    end
    results[#results + 1] = entry
  end
  return results, meta
end

return M
