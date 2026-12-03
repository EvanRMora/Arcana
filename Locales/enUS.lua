local _, ns = ...

local L = setmetatable({}, {
  __index = function(t, key)
    rawset(t, key, key)
    return key
  end,
})
ns.L = L

local locale = GetLocale and GetLocale() or "enUS"
ns.LOCALE = locale

L.portal = "Portal"
L.water = "Water"
L.food = "Food"
L.mage = "Mage"
L.other = "Other"
L.gem = "Mana gem"
L.new = "New"
L.whispered = "Whispered"
L.invited = "Invited"
L.joined = "In group"
L.ported = "Ported"
L.paid = "Paid"
L.thanked = "Thanked"
L.done = "Done"
L.declined = "Declined"
L.left = "Left group"
L.step_whisper = "Whisper"
L.step_invite = "Invite"
L.step_waitjoin = "Waiting for join"
L.step_pickdest = "Pick destination"
L.step_cast = "Cast portal"
L.step_trade = "Open trade"
L.step_fill = "Fill trade"
L.step_accept = "Click Accept"
L.step_short = "Ask for the rest"
L.step_thank = "Thank and remove"
L.step_done = "Done, next customer"
L.step_none = "No customer"
L.help_keys = "Keys: open Key Bindings > AddOns > Arcana to bind Next action, Post ad and the windows. "
  .. "Every action still needs your key press or click."
L.help_messages = "Write several lines and one is picked at random. Fields: {name} {city} {cities} {price} "
  .. "{portalPrice} {supplyPrice} {goods} {paid} {missing} {zone}. Clear the box to restore the default."
L.help_keywords = "Words are added to the built-in lists, separated by spaces or commas. The built-in lists "
  .. "already cover port, portal, tp, water, food, wtb, lf, need, city names, abbreviations and common misspellings."
L.step_busy = "Busy, queue on hold"
L.help_options = "Arcana finds portal, water and food buyers in chat and walks each sale through one button. "
  .. "Every invite, cast, trade and public post still happens on your click or key press. "
  .. "Feature toggles live in the main window under Settings > Features."
