------------------------------------------------------------------------
-- Poisons: aviso al entrar en combate sin veneno.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local enchants, entriesFor, isTracked, weaponInfo = P.enchants, P.entriesFor, P.isTracked, P.weaponInfo

local cdb
ns.OnDB(function(_, b) cdb = b end)

-- Aviso al entrar en combate con un arma vigilada equipada sin veneno (y
-- con algo que ponerle). Discreto: color y sonido de un susurro.
local WARN_TEXT = ns.Lchat["Stealth Buddies: Psst, psst. Your weapons have no poison. Your call."]
local function warnNoPoison()
    if not cdb then return end
    local missing = false
    for _, slot in ipairs({ 16, 17 }) do
        local id = GetInventoryItemID("player", slot)
        -- Sin "id and weaponInfo(id)": el "and" se quedaría solo con el icono.
        local icon, sub
        if id then icon, sub = weaponInfo(id) end
        if icon then
            local w = { id = id, slot = slot, sub = sub, equipped = true }
            if isTracked(w) and not enchants(w).poison and #entriesFor(w) > 0 then
                missing = true
            end
        end
    end
    if not missing then return end
    local info = ChatTypeInfo and ChatTypeInfo.WHISPER
    local r, g, b = 1, 0.5, 1
    if info then r, g, b = info.r, info.g, info.b end
    DEFAULT_CHAT_FRAME:AddMessage(WARN_TEXT, r, g, b)
    local play = PlaySound or (C_Sound and C_Sound.PlaySound)
    if play then pcall(play, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081) end
end

-- Para los demás archivos del módulo.
P.warnNoPoison = warnNoPoison

end) -- ns.Load
