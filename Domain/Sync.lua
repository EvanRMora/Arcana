local _, ns = ...

local Sync = {}
ns.Sync = Sync

Sync.PREFIX = "ArcanaSync"
Sync.PROTO = 1
Sync.MAX = 200

local KINDS = { H = true, C = true, R = true }

function Sync.ValidName(name)
  if type(name) ~= "string" then return false end
  if #name < 2 or #name > 48 then return false end
  if string.find(name, "[%c|:%%]") then return false end
  if string.find(name, "^%s") or string.find(name, "%s$") then return false end
  if not string.find(name, "^[%a\128-\255]") then return false end
  if string.find(name, "[^%a\128-\255%s'%-]") then return false end
  return true
end

function Sync.ValidVersion(version)
  return type(version) == "string" and #version <= 24 and string.find(version, "^[%w%.%-]+$") ~= nil
end

function Sync.Hello(version)
  return "H:" .. Sync.PROTO .. ":" .. tostring(version or "dev")
end

function Sync.Claim(name)
  if not Sync.ValidName(name) then return nil end
  return "C:" .. name
end

function Sync.Release(name)
  if not Sync.ValidName(name) then return nil end
  return "R:" .. name
end

function Sync.Decode(message)
  if type(message) ~= "string" then return nil, "type" end
  if message == "" or #message > Sync.MAX then return nil, "size" end
  local kind, rest = string.match(message, "^(%u):(.+)$")
  if not kind or not KINDS[kind] then return nil, "kind" end
  if kind == "H" then
    local proto, version = string.match(rest, "^(%d+):(.+)$")
    proto = tonumber(proto)
    if not proto or proto < 1 or proto > 999 or not Sync.ValidVersion(version) then return nil, "hello" end
    return { kind = "hello", proto = proto, version = version }
  end
  if not Sync.ValidName(rest) then return nil, "name" end
  return { kind = kind == "C" and "claim" or "release", name = rest }
end
