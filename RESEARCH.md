# Arcana research notes

## PortalShop (the addon to beat)

Sources read: the CurseForge page and its 9 gallery images, and the GitHub repo cHr1ssCS/PortalShop (MIT, release 4.0.1, Dec 2 2026). Arcana copies no code from it.

What it does:

- Answers whispers ("port org pls", "uc", "can u port me to thunder bluff"), quotes the price and invites.
- Reads Trade, General, say and yell for requests like "WTB port UC" or "UC > OG". Skips other sellers' ads and requests that start in another city.
- Sends one offer whisper to public askers (on by default), invites after they answer. Optional instant invite for nearby askers.
- Trade watch: shows what the customer put in, whether it covers the price, whispers the missing amount, counts overpay as tip.
- One big button (and one key) that turns into the paid customer's portal. A row of known portals with a waiting count per city.
- Group upkeep: removes finished customers, converts to raid when full, declines incoming invites and invites back, re-invites people who are still in a group for two minutes.
- Every whisper template is editable, with several lines picked at random. Confirm and thank whispers can be turned off.
- Rotating ads with city, destinations and price filled in, or custom text. Ads go out "on your next key press" (it listens to any key press on the world frame).
- Food and water selling: parses rank names and levels ("crystal water", "lvl 45 water"), fills the trade from bags with the best rank the buyer can use, offers a one-click conjure button when the rank is missing. One price per stack of 20.
- Blocks players who take a portal without paying, shares those reports with other PortalShop mages over a hidden channel, and syncs claimed customers so two PortalShop mages in one city do not overlap.
- Earnings: gold today, gold per hour, ports sold, tips, sales per city, runes left. A month view with a bar per day, a day view with a cumulative gold line, destinations split and every sale.
- Log of the last 300 chat lines it looked at and what it decided.
- Minimap button, LDB feed, slash commands (/ps, open, close, price, key, block, earnings, stats, minimap, log).
- Look: rounded dark panels, pill switches, custom font (Barlow Semi Condensed).

Where Arcana does better:

- A live customer queue you can see and act on: request type, destination, where the asker is (nearby, same zone, city channel, whisper), age, faction check, invite and whisper buttons per row. PortalShop only lists people it has already decided to work with.
- Parser coverage for water, food, generic "lf mage" requests and Forever's Dalaran teleport, with a published test suite of real-world lines (including false positives) that runs in CI.
- User keyword lists for every category (portal, water, food, seller and ignore words), not only fixed tables.
- Nothing fires on an unrelated key press. Ads post only from the Post ad button or its own keybind, with a hard rate limit.
- A full mage console in the same window: every known portal and teleport, highest conjure ranks, mana gems, Arcane Intellect and Brilliance, reagent counts, plus a restock helper at reagent vendors, a stack split helper, conjured stock counter and a drink reminder.
- Earnings by session, day, week and all time, with tips by service, top tippers, average tip, gold per hour and a 14 day bar chart.
- Compact docked queue mode, scale, opacity and lock.

## Forever client and API

- Interface number: 16001. Seen in PortalShop.toc (`## Interface: 16001`), in fitzforge/polestar `addon/Polestar/Polestar.toc` (`## Interface: 16001`), and in the wowforeverguides developer page, which cites Questie_Forever.toc. Client build line is 1.60.x. AddOns folder: `World of Warcraft/_forever_/Interface/AddOns/<Name>/<Name>.toc`.
- API generation: Forever uses the modern Mainline API (Blizzard: "the vast majority of APIs available in 12.1.5"), not the Classic Era 1.15 API. Reported on beta build 69913: `GetSpellInfo` and `GetItemInfo` globals missing. Use `C_Spell`, `C_Item`, `C_Container`, `C_PartyInfo`, `C_ChatInfo`, `C_SpellBook`.
- Midnight-style secret values are active. UnitHealth is documented as secret, unit names can be secret. Every value read from the game goes through an `issecretvalue` guard before compare or math.
- `WOW_PROJECT_ID` is 18 (`WOW_PROJECT_CAMELOT`) on live; do not branch on it alone.
- Combat log events are closed to addons. Secure snippets were reported broken on a beta build, so Arcana uses plain attribute-driven secure buttons and no snippets.

## Protected and hardware-event APIs (design rules)

- `SendChatMessage` / `C_ChatInfo.SendChatMessage` to public channels (SAY, YELL, CHANNEL) needs a hardware event. Arcana only posts ads from a button click or a keybinding, both of which are hardware events. It never listens to unrelated key presses to sneak a post out.
- Whispers and invites (`C_PartyInfo.InviteUnit`) are only sent from the player's click on a row, the Next button or the Next keybind.
- Casting portals, teleports, conjures and buffs needs secure action buttons (`SecureActionButtonTemplate`, `type=spell`). Attributes can only change out of combat, and frames holding secure buttons cannot be shown or hidden in combat. Arcana keeps every secure button on frames it never toggles in combat and defers changes until `PLAYER_REGEN_ENABLED`.
- Trade: `AcceptTrade` is protected and is never called. Putting items in uses `C_Container.PickupContainerItem` plus `ClickTradeButton`, from a click.
- Buying reagents (`BuyMerchantItem`) and splitting stacks happen only from a click.

## Mage spells and items (Forever)

Detected at runtime with `C_SpellBook.IsSpellKnown` / `IsPlayerSpell`, falling back to looking the spell up by name, so changed IDs still resolve.

- Teleports (level 20/30): Stormwind 3561, Ironforge 3562, Undercity 3563, Darnassus 3565, Thunder Bluff 3566, Orgrimmar 3567. Forever adds Teleport: Dalaran (1297659, level 50, both factions, no portal).
- Portals (level 40/50): Stormwind 10059, Ironforge 11416, Orgrimmar 11417, Undercity 11418, Darnassus 11419, Thunder Bluff 11420.
- Conjure Water: 5504, 5505, 5506, 6127, 10138, 10139, 10140 (items 5350, 2288, 2136, 3772, 8077, 8078, 8079).
- Conjure Food: 587, 597, 990, 6129, 10144, 10145, 28612 (items 5349, 1113, 1114, 1487, 8075, 8076, 22895).
- Mana gems: Agate 759, Jade 3552, Citrine 10053, Ruby 10054 (items 5514, 5513, 8007, 8008).
- Arcane Intellect 1459, 1460, 1461, 10156, 10157. Arcane Brilliance 23028. Slow Fall 130. Remove Lesser Curse 475.
- Reagents: Rune of Teleportation 17031, Rune of Portals 17032, Arcane Powder 17020, Light Feather 17056. The Forever Legacy perk Reagent Economy removes rune costs, so Arcana treats a portal that is castable with zero runes as rune free.
- No portal or teleport goes to Exodar, Silvermoon, Shattrath or Theramore in Forever. Dalaran is a level 28 to 33 city/dungeon area reachable by the new teleport.
