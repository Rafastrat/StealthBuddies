# Changelog

## 1.0.1

- Crafting is now two clicks on the same button: "Craft" opens Poisons and, once the recipe is loaded, the button turns into "Start". The game only lets addons craft from a click, so the old automatic start failed ("Interface action failed because of an addon") and got stuck on "Continue".
- Fixed the combat warning ignoring sharpening stones and weightstones.
- The Restock / Crafting window now closes with Escape (except in combat, where the game does not allow it).
- Queued buying waits until the items reach your bags before checking what is still missing. With a slow connection it used to buy again (an extra pack of vials, for example).
- The "purchase complete" message shows what you actually spent.
- The vendor and crafting window no longer try to change while you are in combat (it updates when combat ends).
- Combat bars always track your class ability (Shank, Shifting Power) and the Druid buff (Clearcasting), looked up by spell ID, so they work in any game language. The boxes to type another ability or buff are gone.
- The bundled Japanese font is reduced to the characters the addon uses (4.6 MB to 0.36 MB).
- Less work every second for the poison bar (the weapon list is only rebuilt when bags or equipment change).

## 1.0.0

First release.

- Poison bar for Rogues: one-click poisons and sharpening stones per weapon, low-stock border, learned poisons greyed out.
- PvE and PvP poison profiles with their own order, visible poisons and restock amounts, and a PvP suggestion when targeting enemy players.
- Poison vendor helper: restock list, reagents from your Poisons recipes, price per city by reputation, queued buying and one-button crafting.
- Whisper-style warning when entering combat without poisons.
- English, Spanish, French, German and Japanese interface, with a language selector. Japanese uses the bundled BIZ UDGothic font (SIL OFL 1.1).
- Poisons and combat bars can be turned off separately for each character (General tab).
- Combat bars for Rogues and Druids: combo points, energy or rage, mana, target health, Shank / Shifting Power cooldown and glow, and Clearcasting for Druids. Can be anchored to the target's nameplate.
