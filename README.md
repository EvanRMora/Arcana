# Arcana

A mage companion addon for World of Warcraft: Forever.

Arcana watches chat for people who want a portal, water or food, puts them in a queue, and gives you one Helper window per customer. One button walks the sale: whisper, invite, cast the portal, open the trade, record the tip, thank. It also tracks what you earn and keeps the everyday mage spells and reagents in one place.

Not yet tested in the live game client. The chat parser, the sale steps, the earnings math and a full load against a mocked game API are tested headless. Please report anything that breaks in game.

## Install

Download the zip from the Releases page and unzip it into `World of Warcraft/_forever_/Interface/AddOns`, so you end up with `AddOns/Arcana/Arcana.toc`. Restart the game (a full restart, so the new icon loads) or type `/reload`.

## What it does

- Customer finder for Trade, General, LookingForGroup, say, yell and whispers. Knows city names, abbreviations and common typos, water and food ranks and stack counts. Skips other sellers, group posts and cities no mage can port to.
- Helper window for the current customer with whisper, invite, cast, trade and thank steps on one button or key.
- Earnings by session, day, week and all time, with tips, top tippers and gold per hour.
- Portal and conjure console, prices per service and per city, and a minimum price for food and water.
- Reagent restock prompt at vendors and a drink reminder after combat.

## Features you can switch

All of these are in the main window under Settings > Features.

| Feature | Default | What it does |
|---|---|---|
| Customers tab | on | Buyer history: class, times served, what they bought, total and average tip, last seen, a note. Sort, search, block and unblock. |
| Options entry | on | Arcana page under Esc > Options > AddOns with buttons for the Helper, the main window and Settings. |
| Earnings export | on | CSV copy box on the Earnings tab for the chosen range. |
| Queue position replies | off | Whispers a new buyer their place in line and a rough wait, once per buyer. |
| Price replies | off | Answers "how much", "price", "cost" style whispers with your price list. |
| Busy mode | off | A Helper button and a key that hold the queue and whisper new buyers a brb message once. |
| Group portals | on | When two or more buyers want the same city, offers one batch: invite them all, cast once, trade each. |
| Mage sync | off | Tells other Arcana users in your guild or group which buyer you took, so they drop them. |
| Message log | on | The last 300 customer whispers and chat lines, filterable by customer. |
| Mana reminders | on | Evocation ready, mana gem ready and missing gem alerts while the shop is open. |

Automatic whispers go out at most one per second and never to the same person twice within the repeat time (5 minutes by default). Every invite, cast, trade and public post still needs your click or key press.

## Slash commands

`/arc` works anywhere `/arcana` does.

- `/arcana` show or hide the Helper window
- `/arcana main`, `queue`, `customers`, `services`, `earnings`, `log`, `settings` open the main window on that tab
- `/arcana open`, `/arcana close` start or stop listening to chat
- `/arcana busy` toggle busy mode
- `/arcana options` open the Esc > Options page
- `/arcana price portal 40s`, `price water 25s`, `price food 25s`
- `/arcana add Name [destination]` queue someone by hand
- `/arcana block Name`, `/arcana unblock Name`
- `/arcana compact` toggle the compact Helper
- `/arcana stats` earnings in chat
- `/arcana minimap` show or hide the minimap button
- `/arcana reset` reset window positions

Key bindings are under Key Bindings > AddOns > Arcana: Next action, Next customer, Post ad, Busy mode and window toggles.

## License

MIT. See LICENSE.
