local _, ns = ...

local Theme = {}
ns.Theme = Theme

local WHITE = "Interface\\Buttons\\WHITE8X8"
Theme.WHITE = WHITE
Theme.FONT = "Fonts\\ARIALN.TTF"
Theme.FONT_HEAD = "Fonts\\FRIZQT__.TTF"

Theme.C = {
  bg = { 0.055, 0.058, 0.068, 1 },
  panel = { 0.085, 0.089, 0.104, 1 },
  row = { 0.105, 0.110, 0.128, 1 },
  rowHover = { 0.135, 0.142, 0.166, 1 },
  border = { 0.19, 0.20, 0.235, 1 },
  borderSoft = { 0.14, 0.15, 0.175, 1 },
  text = { 0.92, 0.93, 0.95, 1 },
  dim = { 0.58, 0.60, 0.66, 1 },
  faint = { 0.40, 0.42, 0.47, 1 },
  accent = { 0.45, 0.66, 1.00, 1 },
  accentDim = { 0.22, 0.33, 0.52, 1 },
  good = { 0.36, 0.82, 0.55, 1 },
  warn = { 0.98, 0.76, 0.32, 1 },
  bad = { 0.95, 0.40, 0.40, 1 },
  gold = { 1.00, 0.82, 0.35, 1 },
  pressed = { 0.075, 0.079, 0.093, 1 },
  accentHi = { 0.60, 0.76, 1.00, 1 },
  accentWash = { 0.45, 0.66, 1.00, 0.12 },
  busy = { 0.30, 0.22, 0.08, 1 },
}

local C = Theme.C

function Theme.Fill(frame, color, layer)
  local tex = frame:CreateTexture(nil, layer or "BACKGROUND")
  tex:SetTexture(WHITE)
  tex:SetVertexColor(unpack(color))
  tex:SetAllPoints()
  return tex
end

function Theme.Border(frame, color)
  color = color or C.border
  local edges = {}
  local function edge(a, b, horizontal)
    local tex = frame:CreateTexture(nil, "BORDER")
    tex:SetTexture(WHITE)
    tex:SetVertexColor(unpack(color))
    tex:SetPoint(a)
    tex:SetPoint(b)
    if horizontal then tex:SetHeight(1) else tex:SetWidth(1) end
    if tex.SetSnapToPixelGrid then
      tex:SetSnapToPixelGrid(false)
      tex:SetTexelSnappingBias(0)
    end
    edges[#edges + 1] = tex
  end
  edge("TOPLEFT", "TOPRIGHT", true)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
  edge("TOPLEFT", "BOTTOMLEFT", false)
  edge("TOPRIGHT", "BOTTOMRIGHT", false)
  frame.borderEdges = edges
  return edges
end

function Theme.SetBorderColor(frame, color)
  for _, tex in ipairs(frame.borderEdges or {}) do tex:SetVertexColor(unpack(color)) end
end

function Theme.Text(parent, size, color, layer, head)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(head and Theme.FONT_HEAD or Theme.FONT, size or 12, "")
  fs:SetTextColor(unpack(color or C.text))
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.6)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

function Theme.Panel(parent, color)
  local frame = CreateFrame("Frame", nil, parent)
  Theme.Fill(frame, color or C.panel)
  Theme.Border(frame, C.borderSoft)
  return frame
end

function Theme.FadeIn(frame, seconds)
  if UIFrameFadeIn then
    frame:SetAlpha(0)
    UIFrameFadeIn(frame, seconds or 0.15, 0, frame.targetAlpha or 1)
  end
end

function Theme.Hex(color)
  return string.format("%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

function Theme.Colorize(text, color)
  return "|cff" .. Theme.Hex(color) .. tostring(text) .. "|r"
end

function Theme.StatusColor(status)
  if status == "paid" or status == "done" or status == "thanked" or status == "ported" then return C.good end
  if status == "declined" or status == "left" then return C.bad end
  if status == "joined" then return C.accent end
  if status == "invited" or status == "whispered" then return C.warn end
  return C.dim
end
