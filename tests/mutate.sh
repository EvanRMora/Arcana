#!/bin/sh
set -u
SRC=${1:-/opt/data/workspace/arcana}
QA=$(cd "$(dirname "$0")/.." && pwd)
LUA=${LUA:-/opt/data/tools/lua51/bin/lua}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

prep() {
  rm -rf "$WORK/t"
  cp -r "$SRC" "$WORK/t"
  rm -rf "$WORK/t/.git"
}

fails() {
  "$LUA" "$QA/tests/load.lua" "$WORK/t" --flavor=classic_era 2>&1 | grep '^FAIL' | sed 's/  \[.*//' | sort -u
}

prep
fails > "$WORK/base"
echo "baseline failures: $(wc -l < "$WORK/base")"

caught=0
missed=0
run() {
  name=$1
  file=$2
  expr=$3
  prep
  python3 - "$WORK/t/$file" "$expr" <<'PY'
import sys
path, expr = sys.argv[1], sys.argv[2]
old, new = expr.split("=>", 1)
s = open(path).read()
if old not in s:
    print("PATTERN NOT FOUND: " + old)
    sys.exit(3)
open(path, "w").write(s.replace(old, new, 1))
PY
  [ $? -eq 3 ] && { echo "SKIP   $name"; return; }
  fails > "$WORK/now"
  new=$(comm -13 "$WORK/base" "$WORK/now" | head -1)
  if [ -n "$new" ]; then
    caught=$((caught + 1))
    echo "CAUGHT $name: $new"
  else
    missed=$((missed + 1))
    echo "MISSED $name"
  fi
}

run "typo widget method" "UI/Widgets.lua" 'b:SetSize(width or 90, height or 22)=>b:SetSzie(width or 90, height or 22)'
run "nil global call" "Core/Api.lua" 'return GetTime()=>return GetTimme()'
run "unknown event" "Features/Spells.lua" 'ns.On("PLAYER_LEVEL_UP"=>ns.On("LEARNED_SPELL_IN_TAB"'
run "public post outside click" "Features/Customers.lua" 'if customer and why == "added" then ns.Ping() end=>if customer and why == "added" then ns.Ping() ns.SendPublic("hi", "SAY") end'
run "secure change in combat" "UI/Helper.lua" 'Secure.Run("helper-next", armNext)=>armNext()'
run "show secure frame in combat" "UI/Main.lua" 'ns.Secure.Run("shown:" .. tostring(frame), function()=>(function(f) f() end)(function()'
run "bad script handler" "UI/Widgets.lua" 'b:SetScript("OnLeave", function(self)=>b:SetScript("OnMouseLeave", function(self)'
run "toc order swap" "Arcana.toc" 'Core\Init.lua=>UI\Toolkit.lua'
run "error inside event handler" "Features/Service.lua" 'trade.offered = ns.TradeTargetMoney()=>trade.offered = ns.TradeTargetMoney() + nil'
run "stray global" "UI/Queue.lua" 'local ROWS = 13=>ROWS = 13'
run "ledger tip wrong" "Domain/Ledger.lua" 'tip = math.max(0, paid - price),=>tip = 0,'
run "bad anchor point" "UI/Widgets.lua" 'b.label:SetPoint("CENTER")=>b.label:SetPoint("MIDDLE")'
run "missing template" "UI/Widgets.lua" '"UIPanelScrollFrameTemplate"=>"UIPanelScrollFrameTemplat"'
run "invite skips hardware" "Features/Service.lua" 'ns.Invite(c.fullName or c.name)=>C_Timer.After(0, function() ns.Invite(c.fullName or c.name) end)'
echo "mutants caught $caught, missed $missed"
