--[[
    w_lumberjack — Client (100% w_lib interfaces & world helpers)
    Uses w.prompt.at, w.blip, lib.registerContext, lib.inputDialog, lib.alertDialog, lib.progressBar, lib.skillCheck, lib.notify.
]]

local blips = {}
local sawmillPrompts = {}
local sawmillNpcs = {}
local treePrompt = nil
local nearbyTree = nil
local busy = false

local treeHashes = {}
for i = 1, #Config.Trees do
    treeHashes[joaat(Config.Trees[i])] = true
end

local restrictedTownHashes = {}
for i = 1, #Config.RestrictedTowns do
    restrictedTownHashes[joaat(Config.RestrictedTowns[i])] = true
end

local function notify(msg, kind)
    lib.notify({ description = msg, type = kind or 'inform' })
end

local function loadModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelValid(hash) then return nil end
    if HasModelLoaded(hash) then return hash end
    RequestModel(hash)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Wait(25) end
    return HasModelLoaded(hash) and hash or nil
end

local function canPlayerChop(ped)
    return not (IsPedDeadOrDying(ped, true) or IsPedRagdoll(ped) or IsPedFalling(ped)
        or IsPedOnMount(ped) or IsPedInAnyVehicle(ped, false) or IsEntityInWater(ped)
        or IsPedClimbing(ped) or not IsPedOnFoot(ped))
end

local function isInRestrictedTown(coords)
    local town = Citizen.InvokeNative(0x43AD8FC02B429D33, coords.x, coords.y, coords.z, 1)
    return town and restrictedTownHashes[town] == true
end

local function findNearbyTree(coords)
    if isInRestrictedTown(coords) then return nil end
    local itemSet = CreateItemset(true)
    local size = Citizen.InvokeNative(0x59B57C4B06531E1E, coords, 2.0, itemSet, 3, Citizen.ResultAsInteger())
    local found = nil
    for i = 0, size - 1 do
        local ent = GetIndexedItemInItemset(i, itemSet)
        if treeHashes[GetEntityModel(ent)] then
            local pos = GetEntityCoords(ent)
            found = {
                key    = ('tree:%d:%d'):format(math.floor(pos.x / 3), math.floor(pos.y / 3)),
                coords = pos,
            }
            break
        end
    end
    if IsItemsetValid(itemSet) then DestroyItemset(itemSet) end
    return found
end

local function attemptChop(tree)
    if busy or not tree then return end
    local ped = PlayerPedId()
    if not canPlayerChop(ped) then return end

    local ok, reason, extra = w.callback.await(WLumberjack.CB.CAN_CHOP, false, tree.key, tree.coords)
    if not ok then
        if reason == 'no_axe' then
            notify(locale('err_no_axe'), 'error')
        elseif reason == 'cooldown' then
            notify(locale('err_cooldown', tonumber(extra) or 10), 'warning')
        elseif reason == 'too_far' then
            notify(locale('err_too_far'), 'error')
        else
            notify(locale('err_failed'), 'error')
        end
        return
    end

    busy = true
    SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
    TaskTurnPedToFaceCoord(ped, tree.coords.x, tree.coords.y, tree.coords.z, 600)
    Wait(400)

    local axeObj = nil
    local axeHash = loadModel(Config.AxeModel or 'p_axe02x')
    if axeHash then
        local c = GetEntityCoords(ped)
        axeObj = CreateObject(axeHash, c.x, c.y, c.z, true, true, false)
        AttachEntityToEntity(axeObj, ped, GetPedBoneIndex(ped, 7966),
            0.03, 0.03, 0.02, 0.0, 0.0, -1.5, true, true, false, true, 1, true)
        SetModelAsNoLongerNeeded(axeHash)
    end

    if pcall(lib.requestAnimDict, Config.ChopAnimDict) then
        TaskPlayAnim(ped, Config.ChopAnimDict, Config.ChopAnimClip, 3.0, 3.0, -1, 17, 0, false, false, false)
    end

    local bonusCut = false
    if Config.UseSkillCheck then
        bonusCut = lib.skillCheck({ 'easy', 'medium' }, { 'w', 'a', 's', 'd' }) == true
    end

    local done = lib.progressBar({
        duration = Config.ChopDurationMs or 6500,
        label = locale('progress_chopping'),
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, combat = true, car = true },
    })

    ClearPedTasksImmediately(ped)
    if axeObj and DoesEntityExist(axeObj) then
        SetEntityAsMissionEntity(axeObj, true, true)
        DeleteObject(axeObj)
    end

    if not done then
        busy = false
        notify(locale('err_cancelled'), 'warning')
        return
    end

    local ok2, res = w.callback.await(WLumberjack.CB.FINISH_CHOP, false, tree.key, bonusCut)
    busy = false

    if not ok2 then
        notify(locale(res == 'cant_carry' and 'err_cant_carry' or 'err_failed'), 'error')
        return
    end

    if res.summary and res.summary ~= '' then
        notify(locale(res.bonus and 'chopped_bonus' or 'chopped_reward', res.summary), 'success')
    end
    if res.broke then
        notify(locale('axe_broke'), 'warning')
    end
end

-- Sawmill & Timber Yard Menus
local function openSawmillMenu(mill)
    if busy or not mill then return end
    local state = w.callback.await(WLumberjack.CB.GET_SAWMILL, false, mill.id)
    if not state then
        notify(locale('err_failed'), 'error')
        return
    end

    local options = {
        {
            title = locale('opt_process', state.logCount or 0),
            description = locale('opt_process_desc'),
            icon = 'tree',
            event = WLumberjack.EV.OPEN_PROCESS,
            args = { millId = mill.id, recipes = state.recipes or {} },
        },
        {
            title = locale('opt_sell'),
            description = locale('opt_sell_desc', state.totalSellCount or 0),
            icon = 'sack-dollar',
            event = WLumberjack.EV.OPEN_SELL,
            args = { millId = mill.id, items = state.sellItems or {} },
        },
    }

    if (state.totalSellCount or 0) > 0 and (state.totalSellValue or 0) > 0 then
        options[#options + 1] = {
            title = locale('opt_sell_all', state.totalSellValue),
            description = locale('opt_sell_all_desc'),
            icon = 'coins',
            event = WLumberjack.EV.SELL_ALL,
            args = { millId = mill.id, totalValue = state.totalSellValue },
        }
    end

    if Config.Shop and Config.Shop.enabled and state.shopItems and #state.shopItems > 0 then
        options[#options + 1] = {
            title = locale('opt_shop'),
            description = locale('opt_shop_desc'),
            icon = 'basket-shopping',
            event = WLumberjack.EV.OPEN_SHOP,
            args = { millId = mill.id, shopItems = state.shopItems },
        }
    end

    lib.registerContext({
        id = WLumberjack.MENU.SAWMILL_MAIN,
        title = locale('sawmill_menu_title', locale(mill.label or mill.id)),
        options = options,
    })
    lib.showContext(WLumberjack.MENU.SAWMILL_MAIN)
end

AddEventHandler(WLumberjack.EV.OPEN_PROCESS, function(args)
    if type(args) ~= 'table' then return end
    local options = {}
    for i = 1, #(args.recipes or {}) do
        local r = args.recipes[i]
        options[#options + 1] = {
            title = r.outputLabel,
            description = locale('process_recipe_desc', r.inputAmount, r.inputLabel, r.outputAmount, r.outputLabel, r.maxCraftable),
            icon = 'hammer',
            disabled = (r.maxCraftable or 0) < 1,
            event = WLumberjack.EV.DO_PROCESS,
            args = {
                millId      = args.millId,
                recipeId    = r.id,
                inputLabel  = r.inputLabel,
                outputLabel = r.outputLabel,
                max         = r.maxCraftable,
            },
        }
    end

    lib.registerContext({
        id = WLumberjack.MENU.PROCESS,
        title = locale('process_menu_title'),
        menu = WLumberjack.MENU.SAWMILL_MAIN,
        options = options,
    })
    lib.showContext(WLumberjack.MENU.PROCESS)
end)

AddEventHandler(WLumberjack.EV.DO_PROCESS, function(args)
    if busy or type(args) ~= 'table' then return end
    local max = math.min(args.max or 0, Config.MaxBatch or 25)
    if max < 1 then
        notify(locale('err_no_logs'), 'warning')
        return
    end

    local qty = max
    if max > 1 then
        local input = lib.inputDialog(locale('qty_dialog_title', args.outputLabel), {
            { type = 'number', label = locale('qty_dialog_label', max), default = max, min = 1, max = max },
        })
        if not input or not tonumber(input[1]) then return end
        qty = math.floor(tonumber(input[1]))
    end
    if qty < 1 then return end

    busy = true
    local done = lib.progressBar({
        duration = math.min((Config.ProcessMsPerLog or 2200) * qty, 14000),
        label = locale('progress_processing', qty, args.inputLabel),
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, combat = true, car = true },
        anim = { dict = Config.SawAnimDict, clip = Config.SawAnimClip, flag = 15 },
    })
    if not done then
        busy = false
        notify(locale('err_cancelled'), 'warning')
        return
    end

    local ok, res = w.callback.await(WLumberjack.CB.PROCESS_LOG, false, args.millId, args.recipeId, qty)
    busy = false

    if not ok then
        if res == 'cant_carry' then
            notify(locale('err_cant_carry'), 'error')
        elseif res == 'no_logs' then
            notify(locale('err_no_logs'), 'error')
        elseif res == 'too_far' then
            notify(locale('err_too_far'), 'error')
        else
            notify(locale('err_failed'), 'error')
        end
        return
    end

    notify(locale('processed_done', res.inCount, args.inputLabel, res.outCount, args.outputLabel), 'success')
end)

AddEventHandler(WLumberjack.EV.OPEN_SELL, function(args)
    if type(args) ~= 'table' then return end
    local items = args.items or {}
    if #items == 0 then
        notify(locale('err_bag_empty'), 'inform')
        return
    end

    local options = {}
    for i = 1, #items do
        local row = items[i]
        options[#options + 1] = {
            title = ('%s  —  $%.2f'):format(row.label, row.price),
            description = locale('sell_item_desc', row.count, row.price),
            icon = 'tree',
            event = WLumberjack.EV.SELL_ONE,
            args = { millId = args.millId, item = row.item, label = row.label, max = row.count },
        }
    end

    lib.registerContext({
        id = WLumberjack.MENU.SELL,
        title = locale('sell_menu_title'),
        menu = WLumberjack.MENU.SAWMILL_MAIN,
        options = options,
    })
    lib.showContext(WLumberjack.MENU.SELL)
end)

AddEventHandler(WLumberjack.EV.SELL_ONE, function(args)
    if busy or type(args) ~= 'table' then return end
    local qty = args.max or 1
    if qty > 1 then
        local input = lib.inputDialog(locale('qty_dialog_title', args.label), {
            { type = 'number', label = locale('qty_dialog_label', qty), default = qty, min = 1, max = qty },
        })
        if not input or not tonumber(input[1]) then return end
        qty = math.floor(tonumber(input[1]))
    end
    if qty < 1 then return end

    busy = true
    local ok, res = w.callback.await(WLumberjack.CB.SELL_ITEM, false, args.millId, args.item, qty)
    busy = false

    if not ok then
        notify(locale(res == 'too_far' and 'err_too_far' or 'err_failed'), 'error')
        return
    end
    notify(locale('sold_item', res.count, args.label, res.payout), 'success')
end)

AddEventHandler(WLumberjack.EV.SELL_ALL, function(args)
    if busy or type(args) ~= 'table' then return end
    local confirm = lib.alertDialog({
        header = locale('confirm_sell_all_header'),
        content = locale('confirm_sell_all_body', args.totalValue or 0),
        cancel = true,
        labels = { confirm = locale('btn_confirm'), cancel = locale('btn_cancel') },
    })
    if confirm ~= 'confirm' then return end

    busy = true
    local ok, res = w.callback.await(WLumberjack.CB.SELL_ALL, false, args.millId)
    busy = false

    if not ok then
        notify(locale(res == 'too_far' and 'err_too_far' or 'err_failed'), 'error')
        return
    end
    notify(locale('sold_all', res.totalCount, res.totalPayout), 'success')
end)

AddEventHandler(WLumberjack.EV.OPEN_SHOP, function(args)
    if type(args) ~= 'table' then return end
    local options = {}
    for i = 1, #(args.shopItems or {}) do
        local s = args.shopItems[i]
        options[#options + 1] = {
            title = ('%s  —  $%.2f'):format(s.label, s.price),
            description = locale('shop_item_desc', s.price, s.count),
            icon = 'cart-shopping',
            event = WLumberjack.EV.BUY_ITEM,
            args = { millId = args.millId, index = s.index, label = s.label },
        }
    end

    lib.registerContext({
        id = WLumberjack.MENU.SHOP,
        title = locale('shop_menu_title'),
        menu = WLumberjack.MENU.SAWMILL_MAIN,
        options = options,
    })
    lib.showContext(WLumberjack.MENU.SHOP)
end)

AddEventHandler(WLumberjack.EV.BUY_ITEM, function(args)
    if busy or type(args) ~= 'table' then return end
    busy = true
    local ok, res, extra = w.callback.await(WLumberjack.CB.BUY_SUPPLY, false, args.millId, args.index)
    busy = false

    if not ok then
        if res == 'not_enough_money' then
            notify(locale('err_not_enough_money', tonumber(extra) or 0), 'error')
        elseif res == 'cant_carry' then
            notify(locale('err_cant_carry'), 'error')
        elseif res == 'too_far' then
            notify(locale('err_too_far'), 'error')
        else
            notify(locale('err_failed'), 'error')
        end
        return
    end
    notify(locale('bought_supply', res.count, args.label, res.price), 'success')
end)

-- Cleanup helper
local function cleanup()
    if treePrompt and treePrompt.remove then treePrompt.remove() end
    treePrompt = nil

    for i = 1, #sawmillPrompts do
        if sawmillPrompts[i] and sawmillPrompts[i].remove then sawmillPrompts[i].remove() end
    end
    sawmillPrompts = {}

    for i = 1, #blips do
        if blips[i] then w.blip.remove(blips[i]) end
    end
    blips = {}

    for id, npc in pairs(sawmillNpcs) do
        if npc and DoesEntityExist(npc) then DeleteEntity(npc) end
        sawmillNpcs[id] = nil
    end
end

CreateThread(function()
    -- Sawmills & Timber Yards
    for i = 1, #Config.Sawmills do
        local m = Config.Sawmills[i]
        local pos = vec3(m.coords.x, m.coords.y, m.coords.z)
        local name = locale(m.label or m.id)

        if Config.Blip and Config.Blip.enabled then
            blips[i] = w.blip.create(pos, name, Config.Blip.sprite, nil, nil, Config.Blip.scale)
        end

        sawmillPrompts[i] = w.prompt.at({
            coords = pos,
            distance = Config.InteractDistance or 2.6,
            title = locale('prompt_sawmill_title', name),
            prompts = {
                {
                    key = Config.Key or 'J',
                    label = locale('prompt_sawmill_open'),
                    hold = false,
                    onComplete = function()
                        openSawmillMenu(m)
                    end,
                },
            },
            canInteract = function()
                return not busy
            end,
        })
    end

    -- Dynamic wild forest tree prompt
    treePrompt = w.prompt.at({
        coords = vec3(0.0, 0.0, 0.0),
        distance = 2.6,
        title = locale('prompt_tree_title'),
        prompts = {
            {
                key = Config.Key or 'J',
                label = locale('prompt_chop_tree'),
                hold = false,
                onComplete = function()
                    if nearbyTree then
                        attemptChop(nearbyTree)
                    end
                end,
            },
        },
        canInteract = function()
            return not busy and nearbyTree ~= nil and canPlayerChop(PlayerPedId())
        end,
    })

    local spawnDist = Config.SpawnNpcDistance or 60.0
    local despawnDist = spawnDist + 15.0
    while true do
        local ped = PlayerPedId()
        local pCoords = GetEntityCoords(ped)

        -- Stream sawmill NPCs
        for i = 1, #Config.Sawmills do
            local m = Config.Sawmills[i]
            local pos = vec3(m.coords.x, m.coords.y, m.coords.z)
            local dist = #(pCoords - pos)
            local existing = sawmillNpcs[m.id]

            if dist <= spawnDist and (not existing or not DoesEntityExist(existing)) then
                local hash = loadModel(m.model or 'u_m_m_bht_mineforeman')
                if hash then
                    local npc = CreatePed(hash, m.coords.x, m.coords.y, m.coords.z - 1.0, m.coords.w or 0.0, false, false, false, false)
                    if npc and npc ~= 0 then
                        Citizen.InvokeNative(0x283978A15512B2FE, npc, true)
                        PlaceEntityOnGroundProperly(npc, true)
                        FreezeEntityPosition(npc, true)
                        SetEntityInvincible(npc, true)
                        SetBlockingOfNonTemporaryEvents(npc, true)
                        sawmillNpcs[m.id] = npc
                    end
                    SetModelAsNoLongerNeeded(hash)
                end
            elseif dist > despawnDist and existing then
                if DoesEntityExist(existing) then DeleteEntity(existing) end
                sawmillNpcs[m.id] = nil
            end
        end

        -- Scan nearby choppable forest trees
        if not busy and canPlayerChop(ped) then
            nearbyTree = findNearbyTree(pCoords)
            if nearbyTree and treePrompt then
                treePrompt.setCoords(nearbyTree.coords)
            end
        else
            nearbyTree = nil
        end

        Wait(900)
    end
end)

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    cleanup()
end)
