------------------------------------------------------------------------
-- Poisons: compra en cola en el vendedor.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local Lchat = ns.Lchat
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local say =
    ns.say

local enterCraftMode, mBuy, merchant, money, plan = P.enterCraftMode, P.mBuy, P.merchant, P.money, P.plan

-- Compra en cola: el servidor descarta compras enviadas todas a la vez, así
-- que se manda una cada BUY_DELAY segundos. Al acabar cada ronda se vuelve a
-- calcular lo que falta con lo que ya hay en la mochila y se repite, hasta
-- completar o dejar de avanzar (bolsas llenas, sin dinero...).
--
-- Antes de recalcular hay que esperar a que lo comprado llegue a la mochila:
-- con el servidor lejos puede tardar más de un segundo, y contar antes de
-- tiempo hacía comprar otra vez (un pack de 5 viales de más, por ejemplo).
-- Se espera a que llegue todo lo pedido, o a que las cantidades dejen de
-- cambiar durante SETTLE segundos (compras rechazadas), como mucho MAX_WAIT.
local BUY_DELAY, MAX_ROUNDS = 0.5, 5
local POLL, SETTLE, MAX_WAIT = 0.25, 2.5, 8
local GetItemCount = ns.GetItemCount

local function buildCalls()
    local calls = {}
    for _, p in ipairs(plan) do
        if p.lots > 0 then
            calls.expect = calls.expect or {}
            -- Lo que deberías tener al llegar todo: lo de ahora más lo pedido.
            calls.expect[p.id] = (calls.expect[p.id] or (GetItemCount(p.id) or 0)) + p.buy
            -- BuyMerchantItem(índice, unidades): en Forever la cantidad va en
            -- unidades aunque se venda en lotes (Polestar QoL/Buy.lua). Cada
            -- compra, lotes enteros y sin pasar del límite del vendedor.
            local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(p.index)) or p.stack
            local per = maxStack >= p.stack and (maxStack - maxStack % p.stack) or p.stack
            local left = p.buy
            while left > 0 do
                local q = math.min(left, per)
                tinsert(calls, { index = p.index, qty = q })
                left = left - q
            end
        end
    end
    return calls
end

local function planUnits()
    local n, cost = 0, 0
    for _, p in ipairs(plan) do n = n + p.buy; cost = cost + p.cost end
    return n, cost
end

local function finishBuying(complete)
    local b = merchant.buying
    merchant.buying = nil
    mBuy:SetText(L["Buy"])
    if complete then
        local spent = b and math.max(0, b.startMoney - GetMoney()) or 0
        say(Lchat["purchase complete: "] .. money(spent) .. ".")
        enterCraftMode()
    else
        say(Lchat["could not buy everything (bags full or not enough money?). Check the list."])
        merchant.Update()
    end
end

local buyStep
buyStep = function()
    local b = merchant.buying
    if not b then return end
    if not (MerchantFrame and MerchantFrame:IsShown()) then
        merchant.buying = nil
        mBuy:SetText(L["Buy"])
        say(Lchat["purchase stopped: you closed the vendor."])
        return
    end
    local c = b.calls[b.i]
    if c then
        BuyMerchantItem(c.index, c.qty)
        b.i = b.i + 1
        C_Timer.After(BUY_DELAY, buyStep)
        return
    end
    -- Fin de la ronda: esperar a que lleguen los objetos y recalcular.
    local expect = b.calls.expect or {}
    local started, lastChange, lastSig = GetTime(), GetTime(), nil
    local function arrived()
        local all, parts = true, {}
        for id, n in pairs(expect) do
            local have = GetItemCount(id) or 0
            if have < n then all = false end
            parts[#parts + 1] = id .. "=" .. have
        end
        table.sort(parts)
        return all, table.concat(parts, ",")
    end
    local function waitItems()
        if merchant.buying ~= b then return end
        if not (MerchantFrame and MerchantFrame:IsShown()) then return buyStep() end
        local all, sig = arrived()
        local now = GetTime()
        if sig ~= lastSig then lastSig, lastChange = sig, now end
        if not all and now - lastChange < SETTLE and now - started < MAX_WAIT then
            C_Timer.After(POLL, waitItems)
            return
        end
        ns.dlog("compra: ronda %d, objetos %s tras %.1fs", b.rounds,
            all and "recibidos" or "sin llegar del todo", now - started)
        merchant.Update()
        local remaining, cost = planUnits()
        if remaining == 0 then
            finishBuying(true)
        elseif b.rounds >= MAX_ROUNDS or remaining >= b.lastRemaining or cost > GetMoney() then
            finishBuying(false)
        else
            b.rounds = b.rounds + 1
            b.lastRemaining = remaining
            b.calls, b.i = buildCalls(), 1
            buyStep()
        end
    end
    C_Timer.After(POLL, waitItems)
end

mBuy:SetScript("OnClick", function()
    if merchant.buying then return end
    local units, total = planUnits()
    if units == 0 then return end
    if total > GetMoney() then say(Lchat["you do not have enough money."]); return end
    -- Lo gastado se calcula al final con el dinero que tenías al empezar.
    merchant.buying = { calls = buildCalls(), i = 1, rounds = 1, lastRemaining = units,
        startMoney = GetMoney() }
    mBuy:SetText(L["Buying..."])
    mBuy:Disable()
    buyStep()
end)

end) -- ns.Load
