# Arcana

A mage companion addon for World of Warcraft: Forever. It finds people asking for portals, water and food in chat, puts them in a queue, and walks each sale through one button: whisper, invite, cast the portal, trade, thank. It also tracks what you earn and carries the everyday mage tools.

It has not been tested in the live game client. The parser, the customer state machine, the earnings math and a full load of the addon against a mocked WoW API are tested headless in CI. Please report anything that breaks in game.

## Install

Download the zip from the Releases page and unzip it into `World of Warcraft/_forever_/Interface/AddOns`, so the path ends in `AddOns/Arcana/Arcana.toc`. Restart the game or type `/reload`.

## Slash commands

- `/arcana` show or hide the helper window (`/arc` works too)
- `/arcana main`, `queue`, `services`, `earnings`, `settings` open the main window on that tab
- `/arcana open`, `/arcana close` start or stop listening to chat
- `/arcana price portal 40s`, `price water 25s`, `price food 25s`
- `/arcana add Name [destination]` queue someone by hand
- `/arcana block Name`, `/arcana unblock Name`
- `/arcana compact` toggle the compact helper
- `/arcana stats` earnings in chat
- `/arcana minimap` show or hide the minimap button
- `/arcana reset` reset window positions

Key bindings are under Key Bindings > AddOns > Arcana: Next action, Next customer, Post ad, and window toggles.

## Features

- Helper window built around one customer at a time. The card shows who they are, what they asked for, the chat line, where they are, how long ago, what they owe and what they paid. One big Next action button steps through whisper, invite, cast the portal, open or fill the trade, thank and remove, done. Smaller buttons let you skip or repeat a step. Bind Next action to a key and the whole sale runs on one key.
- Status follows game events: joining the group, the portal cast, the trade money and its completion, declined invites, leaving the group.
- Customer finder reading Trade, General, LookingForGroup, say, yell, whispers and optionally guild. It knows city names, abbreviations (SW, IF, Darn, Org, UC, TB, Dal) and common misspellings, "UC > OG" style routes, water and food ranks and stack counts. It skips sellers, other mages advertising, LFG posts, potions and general chatter.
- Queue tab with name, request, destination, where they are, status and age, plus whisper, invite and remove buttons per row. Shift-click remove to block. A cooldown stops the same person from being re-added, and stale requests drop off.
- Extra keywords and ignore phrases are configurable.
- Trade helper that fills water and food stacks from your bags at the rank the buyer can use, shows what they offered, records the payment and tip, and whispers a short payment. You still click Accept.
- Ads with your destinations and prices filled in, or your own lines, posted only from the Post ad button or its key, with a minimum gap between posts.
- Services tab with secure buttons for every known portal and teleport, highest conjure ranks, mana gem, Arcane Intellect, Arcane Brilliance, Slow Fall and Remove Lesser Curse, prices per service, reagent counts and conjured stock.
- Earnings by session, today, 7 days and all time: total, tips, customers, average tip, gold per hour, a 14 day bar chart, sales by service and destination, top tippers. Repeat customers show their history on the card.
- Reagent restock at vendors (Rune of Teleportation, Rune of Portals, Arcane Powder, Light Feather) with one Buy all click, a water and food stack splitter, and a drink reminder after combat.
- Editable whisper and ad templates with a live preview.
- Minimap button and a LibDataBroker launcher when LDB is installed. Scale, opacity and lock for both windows.

## What you still do yourself

The game does not let addons cast spells, accept trades, post in public channels, invite or remove people without a real click or key press. Every one of those happens on your click or your key. Secure buttons cannot change during combat, so portal button updates wait until combat ends.

## License

MIT. See LICENSE.
