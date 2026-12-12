<!--
Texto para la página del proyecto en CurseForge (no va dentro del addon).

Resumen (campo "Summary", máx. ~100 caracteres):
Rogue & Druid helper for WoW Forever: one-click poisons, vendor restock and crafting, combat bars.

Categorías sugeridas: Class (Rogue, Druid), Combat, Professions.
Versión de juego: WoW Forever (Interface 16001). Licencia: MIT.
-->

# Stealth Buddies

**Rogue and Druid helper for WoW Forever.** One-click poisons, a poison vendor that restocks and crafts for you, and compact combat bars for your target.

> Made and tested on the WoW Forever client (Interface 16001).

## Rogues

### Poison bar
- One row per weapon (equipped, and soulbound weapons in your bags) with every poison and sharpening stone that fits it. **Left-click** to apply.
- A **red border** warns you when a poison is running low; poisons you learned but are not carrying are shown greyed out.
- The bar hides while your weapons are poisoned and comes back when a poison wears off.
- **PvE and PvP profiles**, each with its own order, visible poisons and restock amounts.
- **PvP suggestion**: target an enemy player while carrying a PvE poison and the bar offers your PvP ones.
- **Alt + drag** to move it.

### Poison vendor
- Next to the vendor window: what to buy to restock, the total cost, and the price in every city according to your reputation.
- Reagents are worked out from your Poisons recipes. Packs (such as vials) are counted by unit, so a reagent shared by two poisons is bought once.
- **Buy** queues the purchases and waits for them to reach your bags. Then the window switches to **Crafting**: **Craft** opens Poisons and **Start** crafts what is missing.

### Combat warning
- A whisper-coloured message, with the whisper sound, when you enter combat with an unpoisoned weapon.

## Rogues and Druids: combat bars
- Combo points, energy (rage in Bear Form), mana (Druids) and target health in one small frame, optionally on top of the target's nameplate.
- **Rogue**: *Shank* with its cooldown, glowing when ready and its energy would not be wasted.
- **Druid**: *Shifting Power* on the left, *Clearcasting* on the right.
- Width, height, combo point shape and position can be configured. Works in dungeons, where the game hides some values from addons.

## Languages
English, Spanish, French, German and Japanese (with the bundled BIZ UDGothic font). Pick the language in the **General** tab.

## Commands
- `/sbud` — settings
- `/sbud test` — show the poison bar even if your weapons are poisoned
- `/sbud combat test` — show the combat bars without a target
- `/sbud reset` — move the poison bar back to its default place
- `/sbud status` — what poison and stone each weapon has

Each module (poisons, combat bars) can be turned off per character in the **General** tab.

---

# Stealth Buddies (español)

**Ayudas para pícaros y druidas en WoW Forever.** Venenos con un clic, un vendedor de venenos que repone y fabrica por ti, y barras de combate compactas para tu objetivo.

- **Barra de venenos**: una fila por arma con sus venenos y piedras, perfiles PvE y PvP, aviso de pocas unidades y sugerencia de venenos PvP al seleccionar a un jugador enemigo.
- **Vendedor de venenos**: qué comprar, coste, precio por ciudad según tu reputación, compra en cola (los packs se cuentan por unidades) y fabricación en dos clics: **Fabricar** y **Comenzar**.
- **Aviso** con color y sonido de susurro al entrar en combate sin veneno.
- **Barras de combate** (pícaros y druidas): puntos de combo, energía o ira, maná y vida del objetivo.

Configuración: `/sbud`. Licencia MIT.
