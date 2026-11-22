--[[
    w_lumberjack — Server Authority
    Validates axe ownership, per-tree cooldowns, proximity, timber yields, sawmill processing, and sales.
]]

local WCore = exports.w_core:GetCoreObject()

local treeCooldowns = {}
local pendingChop = {}
local lastActionAt = {}

local recipeMap = {}
for i = 1, #Config.Recipes do
    recipeMap[Config.Recipes[i].id] = Config.Recipes[i]
end

local sellKeys = {}
for itemName in pairs(Config.SellPrices) do
    sellKeys[#sellKeys + 1] = itemName
end
table.sort(sellKeys)

local function round2(v)
    return math.floor((tonumber(v) or 0) * 100 + 0.5) / 100
end

local function getItemLabel(itemName)
    local defs = exports.w_lib:InvItems() or {}
    local def = defs[itemName]
    if def and def.label then
        if type(def.label) == 'table' then
            return def.label[GetConvar('w_lib:locale', 'ar')] or def.label.en or def.label.ar or itemName
        end
        return tostring(def.label)
    end
    return itemName
end

local function findSawmill(id)
    for i = 1, #Config.Sawmills do
        if Config.Sawmills[i].id == id then return Config.Sawmills[i] end
    end
    return nil
end

local function isNearSawmill(src, millId)
    local m = findSawmill(millId)
    if not m then return false end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local pos = vec3(m.coords.x, m.coords.y, m.coords.z)
    return #(GetEntityCoords(ped) - pos) <= (Config.ServerMaxDistance or 8.0)
end

local function payPlayer(player, amount, reason)
    amount = round2(amount)
    if amount <= 0 then return true end
    local account = Config.Account == 'bank' and 'bank' or 'cash'
    local cid = tostring(player.PlayerData.citizenid or '')
    if GetResourceState('w_centralbank') == 'started' then
        return exports.w_lib:EconAdjustPlayer(cid, account, amount, reason) == true
    end
    return player.Functions.AddMoney(account, amount, reason) == true
end

local function chargePlayer(player, amount, reason)
    amount = round2(amount)
    if amount <= 0 then return true end
    local account = Config.Account == 'bank' and 'bank' or 'cash'
    local cid = tostring(player.PlayerData.citizenid or '')
    if GetResourceState('w_centralbank') == 'started' then
        return exports.w_lib:EconAdjustPlayer(cid, account, -amount, reason) == true
    end
    return player.Functions.RemoveMoney(account, amount, reason) == true
end

local function throttled(src, ms)
    local now = GetGameTimer()
    if lastActionAt[src] and (now - lastActionAt[src]) < (ms or 450) then return true end
    lastActionAt[src] = now
    return false
end

-- Chopping authorization
w.callback.register(WLumberjack.CB.CAN_CHOP, function(source, treeKey, treeCoords)
    if type(treeKey) ~= 'string' or treeKey:sub(1, 5) ~= 'tree:' then return false, 'invalid' end

    local axe = Config.AxeItem or 'axe'
    if (tonumber(exports.w_lib:InvGetItemCount(source, axe)) or 0) < 1 then
        return false, 'no_axe'
    end

    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false, 'invalid' end
    if type(treeCoords) == 'vector3' and #(GetEntityCoords(ped) - treeCoords) > (Config.ServerMaxDistance or 8.0) then
        return false, 'too_far'
    end

    local now = os.time()
    local cdUntil = treeCooldowns[treeKey] or 0
    if cdUntil > now then
        return false, 'cooldown', cdUntil - now
    end

    pendingChop[source] = {
        treeKey   = treeKey,
        startedAt = GetGameTimer(),
    }
    return true
end)

-- Complete chopping & award timber/wood/bark/sap
w.callback.register(WLumberjack.CB.FINISH_CHOP, function(source, treeKey, bonusCut)
    local session = pendingChop[source]
    pendingChop[source] = nil
    if not session or session.treeKey ~= treeKey then return false, 'invalid' end

    local minMs = math.floor((Config.ChopDurationMs or 6500) * 0.65)
    if (GetGameTimer() - session.startedAt) < minMs then
        return false, 'too_fast'
    end

    local axe = Config.AxeItem or 'axe'
    if (tonumber(exports.w_lib:InvGetItemCount(source, axe)) or 0) < 1 then
        return false, 'no_axe'
    end

    local y = Config.ChopYield or {}
    local logCount  = math.random(y.logsMin or 1, y.logsMax or 2) + (bonusCut and 1 or 0)
    local woodCount = math.random(y.woodMin or 1, y.woodMax or 3)

    if not exports.w_lib:InvCanCarry(source, 'wood_log', logCount) then
        return false, 'cant_carry'
    end

    local rewards = {}
    if exports.w_lib:InvAddItem(source, 'wood_log', logCount) then
        rewards[#rewards + 1] = ('%dx %s'):format(logCount, getItemLabel('wood_log'))
    end
    if woodCount > 0 and exports.w_lib:InvCanCarry(source, 'wood', woodCount) then
        if exports.w_lib:InvAddItem(source, 'wood', woodCount) then
            rewards[#rewards + 1] = ('%dx %s'):format(woodCount, getItemLabel('wood'))
        end
    end

    local barkChance = (y.barkChance or 45) + (bonusCut and 15 or 0)
    if math.random(1, 100) <= barkChance and exports.w_lib:InvCanCarry(source, 'bark', 1) then
        if exports.w_lib:InvAddItem(source, 'bark', 1) then
            rewards[#rewards + 1] = ('1x %s'):format(getItemLabel('bark'))
        end
    end

    local sapChance = (y.sapChance or 30) + (bonusCut and 15 or 0)
    if math.random(1, 100) <= sapChance and exports.w_lib:InvCanCarry(source, 'wood_sap', 1) then
        if exports.w_lib:InvAddItem(source, 'wood_sap', 1) then
            rewards[#rewards + 1] = ('1x %s'):format(getItemLabel('wood_sap'))
        end
    end

    treeCooldowns[treeKey] = os.time() + (Config.TreeCooldownSec or 75)

    local broke = false
    local breakPct = tonumber(Config.AxeBreakChance) or 0
    if breakPct > 0 and math.random(1, 100) <= breakPct then
        if exports.w_lib:InvRemoveItem(source, axe, 1) then
            broke = true
        end
    end

    return true, {
        summary = table.concat(rewards, ', '),
        bonus   = bonusCut == true,
        broke   = broke,
    }
end)

-- Sawmill state
w.callback.register(WLumberjack.CB.GET_SAWMILL, function(source, millId)
    if not isNearSawmill(source, millId) then return nil end

    local logCount = tonumber(exports.w_lib:InvGetItemCount(source, 'wood_log')) or 0
    local recipes = {}
    for i = 1, #Config.Recipes do
        local r = Config.Recipes[i]
        local have = tonumber(exports.w_lib:InvGetItemCount(source, r.input)) or 0
        local maxCraft = math.min(math.floor(have / (r.inputAmount or 1)), Config.MaxBatch or 25)
        recipes[#recipes + 1] = {
            id           = r.id,
            inputLabel   = getItemLabel(r.input),
            outputLabel  = getItemLabel(r.output),
            inputAmount  = r.inputAmount or 1,
            outputAmount = r.outputAmount or 1,
            maxCraftable = math.max(0, maxCraft),
        }
    end

    local sellItems = {}
    local totalSellCount = 0
    local totalSellValue = 0.0
    for i = 1, #sellKeys do
        local itemName = sellKeys[i]
        local price = round2(Config.SellPrices[itemName] or 0)
        local count = tonumber(exports.w_lib:InvGetItemCount(source, itemName)) or 0
        if count > 0 and price > 0 then
            sellItems[#sellItems + 1] = {
                item  = itemName,
                label = getItemLabel(itemName),
                count = count,
                price = price,
            }
            totalSellCount = totalSellCount + count
            totalSellValue = totalSellValue + (count * price)
        end
    end

    local shopItems = {}
    if Config.Shop and Config.Shop.enabled then
        for i = 1, #Config.Shop.items do
            local s = Config.Shop.items[i]
            shopItems[#shopItems + 1] = {
                index = i,
                item  = s.item,
                label = getItemLabel(s.item),
                price = round2(s.price or 0),
                count = s.count or 1,
            }
        end
    end

    return {
        logCount       = logCount,
        recipes        = recipes,
        sellItems      = sellItems,
        totalSellCount = totalSellCount,
        totalSellValue = round2(totalSellValue),
        shopItems      = shopItems,
    }
end)

-- Mill / split logs
w.callback.register(WLumberjack.CB.PROCESS_LOG, function(source, millId, recipeId, qty)
    if throttled(source, 500) then return false, 'throttled' end
    if not isNearSawmill(source, millId) then return false, 'too_far' end

    local r = type(recipeId) == 'string' and recipeMap[recipeId]
    if not r then return false, 'invalid' end

    qty = math.floor(tonumber(qty) or 0)
    if qty < 1 or qty > (Config.MaxBatch or 25) then return false, 'invalid' end

    local inNeed = (r.inputAmount or 1) * qty
    local outAmt = (r.outputAmount or 1) * qty

    if (tonumber(exports.w_lib:InvGetItemCount(source, r.input)) or 0) < inNeed then
        return false, 'no_logs'
    end

    if not exports.w_lib:InvCanCarry(source, r.output, outAmt) then
        return false, 'cant_carry'
    end

    if not exports.w_lib:InvRemoveItem(source, r.input, inNeed) then
        return false, 'no_logs'
    end

    if not exports.w_lib:InvAddItem(source, r.output, outAmt) then
        exports.w_lib:InvAddItem(source, r.input, inNeed)
        return false, 'add_failed'
    end

    return true, { inCount = inNeed, outCount = outAmt }
end)

-- Sell single lumber item
w.callback.register(WLumberjack.CB.SELL_ITEM, function(source, millId, itemName, qty)
    if throttled(source, 400) then return false, 'throttled' end
    if not isNearSawmill(source, millId) then return false, 'too_far' end

    local price = type(itemName) == 'string' and tonumber(Config.SellPrices[itemName])
    if not price or price <= 0 then return false, 'invalid' end

    qty = math.floor(tonumber(qty) or 0)
    if qty < 1 then return false, 'invalid' end

    local player = WCore.Functions.GetPlayer(source)
    if not player then return false, 'unavailable' end

    local have = tonumber(exports.w_lib:InvGetItemCount(source, itemName)) or 0
    if have < qty then qty = have end
    if qty < 1 then return false, 'empty' end

    if not exports.w_lib:InvRemoveItem(source, itemName, qty) then
        return false, 'remove_failed'
    end

    local payout = round2(price * qty)
    if not payPlayer(player, payout, ('lumberjack:sell:%s'):format(itemName)) then
        exports.w_lib:InvAddItem(source, itemName, qty)
        return false, 'pay_failed'
    end

    return true, { count = qty, payout = payout }
end)

-- Sell all lumber items
w.callback.register(WLumberjack.CB.SELL_ALL, function(source, millId)
    if throttled(source, 800) then return false, 'throttled' end
    if not isNearSawmill(source, millId) then return false, 'too_far' end

    local player = WCore.Functions.GetPlayer(source)
    if not player then return false, 'unavailable' end

    local removed = {}
    local totalCount = 0
    local totalPayout = 0.0

    for i = 1, #sellKeys do
        local itemName = sellKeys[i]
        local price = tonumber(Config.SellPrices[itemName]) or 0
        local count = tonumber(exports.w_lib:InvGetItemCount(source, itemName)) or 0
        if count > 0 and price > 0 then
            if exports.w_lib:InvRemoveItem(source, itemName, count) then
                removed[#removed + 1] = { item = itemName, count = count }
                totalCount = totalCount + count
                totalPayout = totalPayout + (count * price)
            end
        end
    end

    if totalCount == 0 then return false, 'empty' end
    totalPayout = round2(totalPayout)

    if not payPlayer(player, totalPayout, 'lumberjack:sell_all') then
        for i = 1, #removed do
            exports.w_lib:InvAddItem(source, removed[i].item, removed[i].count)
        end
        return false, 'pay_failed'
    end

    return true, { totalCount = totalCount, totalPayout = totalPayout }
end)

-- Buy axe
w.callback.register(WLumberjack.CB.BUY_SUPPLY, function(source, millId, index)
    if throttled(source, 400) then return false, 'throttled' end
    if not isNearSawmill(source, millId) then return false, 'too_far' end
    if not (Config.Shop and Config.Shop.enabled) then return false, 'disabled' end

    index = tonumber(index)
    local entry = index and Config.Shop.items[index]
    if not entry then return false, 'invalid' end

    local player = WCore.Functions.GetPlayer(source)
    if not player then return false, 'unavailable' end

    local count = entry.count or 1
    local price = round2(entry.price or 0)

    if not exports.w_lib:InvCanCarry(source, entry.item, count) then
        return false, 'cant_carry'
    end

    if not chargePlayer(player, price, ('lumberjack:buy:%s'):format(entry.item)) then
        return false, 'not_enough_money', price
    end

    if not exports.w_lib:InvAddItem(source, entry.item, count) then
        payPlayer(player, price, 'lumberjack:buy_refund')
        return false, 'add_failed'
    end

    return true, { count = count, price = price }
end)

AddEventHandler('playerDropped', function()
    pendingChop[source] = nil
    lastActionAt[source] = nil
end)
