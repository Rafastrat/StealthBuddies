<img src="docs/logo.png" alt="Stealth Buddies logo" width="128" align="right">

# Stealth Buddies

Helper addon for **Rogues** and **Druids** in WoW Forever.

Made for the WoW Forever client (Interface 16001).

## Installation

Install it with the CurseForge app, or unzip it into your Forever `Interface\AddOns` folder so that you have `Interface\AddOns\StealthBuddies\StealthBuddies.toc`. Then type `/sbud` in game.

Available in **English**, **Spanish**, **French**, **German** and **Japanese**. It starts in your game's language; pick another one in the **General** tab of the settings (saved for all your characters, applies after reloading the interface).

- **Japanese** uses the font included with the addon, *BIZ UDGothic* (Morisawa), because the game's fonts have no kanji outside Asian clients. Chat messages stay in English, because the chat font cannot show Japanese.
- Translations for other languages are welcome: copy `Locales/esES.lua`, change the code in `ns.NewLocale("esES")`, translate the right-hand side and add the file to the `.toc` and to `ns.LANGS` in `Core/Core.lua`.

## Rogues

### Poison bar
- One row per weapon (equipped weapons and soulbound weapons in your bags) with every poison and sharpening stone that fits it. **Left-click** a poison to apply it.
- **Red border** when a poison is running low; learned poisons you are not carrying are shown **greyed out**.
- The bar hides when your weapons are poisoned and shows up again when a poison wears off.
- **PvE and PvP profiles**: each one has its own order, visible poisons and restock amounts. Pick your main game mode.
- **PvP suggestion**: target an enemy player while your weapons carry a poison that is not in your PvP profile, and the bar offers your PvP poisons.
- **Alt + left-drag** moves the bar.

### Poison vendor
- Next to the vendor window: what to buy to restock your selected poisons (PvE + PvP amounts are added), the total cost and the price in every city according to your reputation.
- Works with vendors that sell poisons or poison reagents. Reagents are calculated from your Poisons recipes.
- **Buy** queues the purchases (packs such as vials are counted by unit, so shared reagents are bought once), then the window switches to **Crafting**.

![The Restock window next to a poison vendor: poisons to craft, reagents to buy, total cost and price per city](docs/screenshots/poison-vendor.png)

![Chat after buying: the items received and "purchase complete" with the amount spent](docs/screenshots/purchase-complete.png)

- Crafting takes two clicks on the same button: **Craft** opens Poisons and, once the recipe is loaded, the button turns into **Start**. If the game stops after one, it shows **Continue N**.

<p>
  <img src="docs/screenshots/crafting-1-craft.png" alt="Crafting window: Craft button for a poison that is missing 6" height="200">
  <img src="docs/screenshots/crafting-2-start.png" alt="Poisons is open and the button now says Start" height="200">
  <img src="docs/screenshots/crafting-3-in-progress.png" alt="Crafting in progress: 3 left" height="200">
</p>

### Combat warning
- A whisper-coloured chat message (with the whisper sound) when you enter combat with an unpoisoned weapon.

![Whisper-coloured warning in chat: your weapons have no poison](docs/screenshots/combat-warning.png)

## Rogues and Druids: combat bars

A small frame for your enemy target: **combo points**, **energy** (rage in Bear Form), **mana** (Druids) and **target health**. It can sit on top of the target's nameplate.

<p>
  <img src="docs/screenshots/combat-bars.png" alt="Combat bars on their own: combo points, energy and target health, with Shank on the left" height="300">
  <img src="docs/screenshots/combat-bars-nameplate.png" alt="Combat bars on top of the target's nameplate: combo points and energy, with Shank on the left" height="300">
</p>

- **Rogue**: *Shank* on the left of the energy bar, with its cooldown. It glows when it is ready and its energy would not be wasted.
- **Druid**: *Shifting Power* on the left, *Clearcasting* on the right while it is active.
- Width, height, combo point shape (circles or rectangles) and position can be configured.
- Works in dungeons, where the game hides some values from addons.

## Modules

The poison tools and the combat bars are separate modules. Turn either of them off for a character in the **General** tab of the settings (`/sbud`); the change applies after reloading the interface.

## Commands

| Command | |
|---|---|
| `/sbud` | Open the settings |
| `/sbud test` | Show the poison bar even if your weapons are poisoned |
| `/sbud combat test` | Show the combat bars without a target |
| `/sbud reset` | Move the poison bar back to its default place |
| `/sbud status` | What poison and stone each weapon has |
| `/sbud debug` | Toggle the debug log (saved on `/reload`) |

## License

MIT. See `LICENSE`.

The Japanese font `Fonts/BIZUDGothic-Regular.ttf` is © The BIZ UDGothic Project Authors and is licensed under the SIL Open Font License 1.1 (`Fonts/OFL-BIZUDGothic.txt`).

---

# Stealth Buddies (español)

Ayudas para **pícaros** y **druidas** en WoW Forever.

- **Barra de venenos**: un clic para aplicar venenos y piedras de afilar a cada arma, perfiles PvE y PvP con su propio orden y sugerencia de venenos PvP al seleccionar a un jugador enemigo.
- **Vendedor de venenos**: qué comprar para reponer (los packs, como los viales, se cuentan por unidades), coste, precios por ciudad según tu reputación, compra en cola y fabricación en dos clics: **Fabricar** abre Venenos y **Comenzar** fabrica.
- **Aviso** con color y sonido de susurro al entrar en combate sin veneno.
- **Barras de combate** (pícaros y druidas): puntos de combo, energía o ira, maná y vida del objetivo, con Apuñalar o Poder cambiante y Lanzamiento libre.

Los venenos y las barras de combate son módulos independientes: puedes desactivar cualquiera de los dos por personaje en la pestaña **General**.

Disponible en inglés, español, francés, alemán y japonés (eliges el idioma en la pestaña **General**; el japonés usa la fuente incluida BIZ UDGothic). Configuración: `/sbud`. Licencia MIT.
