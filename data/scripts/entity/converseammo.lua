package.path = package.path .. ";data/scripts/lib/?.lua"

include ("callable")
include ("faction")
include ("stringutility")
include ("utility")

-- Don't remove or alter the following comment, it tells the game the namespace this script lives in. If you remove it, the script will break.
-- namespace ConverseAmmo
ConverseAmmo = {}

-- server + client state ---------------------------------------------------
-- per-shaft "conserve" flags (shaft index -> true). A conserved shaft is kept empty.
ConverseAmmo.slotConserve = {}
-- ship-wide flag toggled by the two orders (separate from the per-slot flags).
ConverseAmmo.conserveAll = false
-- how many torpedoes we moved from each shaft into storage, so we can restore them.
ConverseAmmo.stashed = {}

-- client only
ConverseAmmo.maxRows = 10
ConverseAmmo.rows = {}
ConverseAmmo.checkboxToShaft = {}
ConverseAmmo.updatingUI = false

local StorageShaft = -1

-- ------------------------------------------------------------------------
-- shared helpers
-- ------------------------------------------------------------------------

function ConverseAmmo.isConserved(shaftIndex)
    if ConverseAmmo.conserveAll then return true end
    return ConverseAmmo.slotConserve[shaftIndex] == true
end

-- ------------------------------------------------------------------------
-- interaction / lifecycle
-- ------------------------------------------------------------------------

-- if this returns false, the script won't be listed in the interaction window on the client
function ConverseAmmo.interactionPossible(playerIndex, option)
    local entity = Entity()
    if not entity or not entity:hasComponent(ComponentType.TorpedoLauncher) then
        return false
    end

    if entity.factionIndex == playerIndex then
        return true, ""
    end

    local player = Player()
    if player and player.allianceIndex and player.allianceIndex ~= 0 and entity.factionIndex == player.allianceIndex then
        return true, ""
    end

    return false
end

function ConverseAmmo.initialize()
    if onServer() then
        -- player/alliance-owned ships only; drop the script from everything else
        local faction = Faction(Entity().factionIndex)
        if not faction or not (faction.isPlayer or faction.isAlliance) then
            terminate()
            return
        end
    end
end

function ConverseAmmo.getUpdateInterval()
    return 0.3
end

-- keeps conserved shafts empty (server), countering any automatic reloading
function ConverseAmmo.updateServer(timeStep)
    ConverseAmmo.reconcile()
end

-- ------------------------------------------------------------------------
-- server: the actual ammo conservation
-- ------------------------------------------------------------------------

function ConverseAmmo.moveAllToStorage(launcher, shaftIndex)
    local moved = 0
    local guard = 0
    while true do
        local num = launcher:getNumTorpedoes(shaftIndex)
        if num <= 0 then break end

        local ok = pcall(function() launcher:moveTorpedoToShaft(shaftIndex, 0, StorageShaft) end)
        if not ok then break end

        -- no progress (e.g. storage full) -> stop to avoid an endless loop
        if launcher:getNumTorpedoes(shaftIndex) >= num then break end

        moved = moved + 1
        guard = guard + 1
        if guard > 200 then break end
    end
    return moved
end

function ConverseAmmo.restoreFromStorage(launcher, shaftIndex, count)
    local moved = 0
    local guard = 0
    while moved < count do
        if launcher:getNumTorpedoes(StorageShaft) <= 0 then break end

        local freeSlots = launcher:getFreeSlots(shaftIndex)
        if not freeSlots or freeSlots <= 0 then break end

        local ok = pcall(function() launcher:moveTorpedoToShaft(StorageShaft, 0, shaftIndex) end)
        if not ok then break end

        -- torpedo didn't fit -> stop
        if launcher:getFreeSlots(shaftIndex) >= freeSlots then break end

        moved = moved + 1
        guard = guard + 1
        if guard > 200 then break end
    end
    return moved
end

function ConverseAmmo.reconcile()
    local entity = Entity()
    if not entity or not entity:hasComponent(ComponentType.TorpedoLauncher) then return end

    local launcher = TorpedoLauncher()
    if not launcher then return end

    local n = launcher.numShafts or 0
    for i = 0, n - 1 do
        if ConverseAmmo.isConserved(i) then
            local moved = ConverseAmmo.moveAllToStorage(launcher, i)
            if moved > 0 then
                ConverseAmmo.stashed[i] = (ConverseAmmo.stashed[i] or 0) + moved
            end
        else
            local stash = ConverseAmmo.stashed[i] or 0
            if stash > 0 then
                local back = ConverseAmmo.restoreFromStorage(launcher, i, stash)
                stash = stash - back
                if stash < 0 then stash = 0 end
                ConverseAmmo.stashed[i] = stash
            end
        end
    end
end

-- ------------------------------------------------------------------------
-- server: state sync + commands (callable from client and via map orders)
-- ------------------------------------------------------------------------

local function callerMayCommand()
    if not callingPlayer then return true end
    local owner = checkEntityInteractionPermissions(Entity(), AlliancePrivilege.ManageShips)
    return owner ~= nil
end

function ConverseAmmo.getState()
    local state = { conserveAll = ConverseAmmo.conserveAll, shafts = {} }

    local entity = Entity()
    if entity and entity:hasComponent(ComponentType.TorpedoLauncher) then
        local launcher = TorpedoLauncher()
        if launcher then
            local n = launcher.numShafts or 0
            for i = 0, n - 1 do
                table.insert(state.shafts, {
                    index = i,
                    conserve = ConverseAmmo.slotConserve[i] == true,
                    num = launcher:getNumTorpedoes(i),
                    stashed = ConverseAmmo.stashed[i] or 0,
                })
            end
        end
    end

    return state
end

-- send state to the interacting player only (safe no-op if they aren't nearby)
function ConverseAmmo.pushStateToCaller()
    if onServer() and callingPlayer then
        pcall(function()
            invokeClientFunction(Player(callingPlayer), "receiveState", ConverseAmmo.getState())
        end)
    end
end

function ConverseAmmo.sendState()
    if onClient() then
        invokeServerFunction("sendState")
        return
    end
    ConverseAmmo.pushStateToCaller()
end
callable(ConverseAmmo, "sendState")

function ConverseAmmo.setSlotConserve(shaftIndex, value)
    if onClient() then
        invokeServerFunction("setSlotConserve", shaftIndex, value)
        return
    end

    if not callerMayCommand() then return end

    if value then
        ConverseAmmo.slotConserve[shaftIndex] = true
    else
        ConverseAmmo.slotConserve[shaftIndex] = nil
    end

    ConverseAmmo.reconcile()
    ConverseAmmo.pushStateToCaller()
end
callable(ConverseAmmo, "setSlotConserve")

function ConverseAmmo.setConserveAll(value)
    if onClient() then
        invokeServerFunction("setConserveAll", value)
        return
    end

    if not callerMayCommand() then return end

    ConverseAmmo.conserveAll = value and true or false

    ConverseAmmo.reconcile()
    ConverseAmmo.pushStateToCaller()
end
callable(ConverseAmmo, "setConserveAll")

-- ------------------------------------------------------------------------
-- persistence
-- ------------------------------------------------------------------------

function ConverseAmmo.secure()
    local conservedSlots = {}
    for i, v in pairs(ConverseAmmo.slotConserve) do
        if v then table.insert(conservedSlots, i) end
    end

    local stashedList = {}
    for i, c in pairs(ConverseAmmo.stashed) do
        if c and c > 0 then table.insert(stashedList, { index = i, count = c }) end
    end

    return {
        conserveAll = ConverseAmmo.conserveAll,
        conservedSlots = conservedSlots,
        stashedList = stashedList,
    }
end

function ConverseAmmo.restore(data)
    if not data then return end

    ConverseAmmo.conserveAll = data.conserveAll or false

    ConverseAmmo.slotConserve = {}
    for _, i in pairs(data.conservedSlots or {}) do
        ConverseAmmo.slotConserve[i] = true
    end

    ConverseAmmo.stashed = {}
    for _, entry in pairs(data.stashedList or {}) do
        if entry and entry.index ~= nil then
            ConverseAmmo.stashed[entry.index] = entry.count or 0
        end
    end
end

-- ------------------------------------------------------------------------
-- client UI (interaction window)
-- ------------------------------------------------------------------------

function ConverseAmmo.initUI()
    local res = getResolution()
    local size = vec2(360, 400)

    local menu = ScriptUI()
    local window = menu:createWindow(Rect(res * 0.5 - size * 0.5, res * 0.5 + size * 0.5))
    menu:registerWindow(window, "Conserve Ammo"%_t)

    window.caption = "Conserve Ammo"%_t
    window.showCloseButton = 1
    window.moveable = 1

    local pad = 10
    local y = 10

    window:createLabel(vec2(pad, y), "Ship-wide torpedo orders"%_t, 15)
    y = y + 24

    local buttonWidth = (size.x - pad * 3) / 2
    local disableButton = window:createButton(Rect(pad, y, pad + buttonWidth, y + 32), "Disable Torpedoes"%_t, "onDisableTorpedoesPressed")
    disableButton.tooltip = "Hold all torpedo fire on this ship (conserve ammunition)."%_t
    local enableButton = window:createButton(Rect(pad * 2 + buttonWidth, y, size.x - pad, y + 32), "Enable Torpedoes"%_t, "onEnableTorpedoesPressed")
    enableButton.tooltip = "Resume torpedo fire on this ship."%_t
    y = y + 40

    ConverseAmmo.statusLabel = window:createLabel(vec2(pad, y), "", 13)
    ConverseAmmo.statusLabel.size = vec2(size.x - pad * 2, 18)
    y = y + 26

    window:createLabel(vec2(pad, y), "Per-shaft conservation"%_t, 15)
    y = y + 22

    for r = 1, ConverseAmmo.maxRows do
        local rowY = y + (r - 1) * 24
        local label = window:createLabel(vec2(pad, rowY + 2), "", 13)
        label.size = vec2(size.x - pad * 2 - 120, 18)

        local checkBox = window:createCheckBox(Rect(size.x - pad - 120, rowY, size.x - pad, rowY + 20), "Conserve"%_t, "onSlotConserveChecked")

        label:hide()
        checkBox:hide()

        ConverseAmmo.rows[r] = { label = label, checkBox = checkBox }
    end

    ConverseAmmo.emptyLabel = window:createLabel(vec2(pad, y), "This ship has no torpedo shafts."%_t, 13)
    ConverseAmmo.emptyLabel.size = vec2(size.x - pad * 2, 18)
    ConverseAmmo.emptyLabel:hide()
end

function ConverseAmmo.onShowWindow()
    invokeServerFunction("sendState")
end

function ConverseAmmo.receiveState(state)
    ConverseAmmo.clientState = state
    ConverseAmmo.refreshUIFromState()
end
callable(ConverseAmmo, "receiveState")

function ConverseAmmo.refreshUIFromState()
    local state = ConverseAmmo.clientState
    if not state then return end

    ConverseAmmo.updatingUI = true

    if ConverseAmmo.statusLabel then
        if state.conserveAll then
            ConverseAmmo.statusLabel.caption = "Status: HOLDING torpedo fire (all shafts)."%_t
            ConverseAmmo.statusLabel.color = ColorRGB(1.0, 0.6, 0.2)
        else
            ConverseAmmo.statusLabel.caption = "Status: torpedoes enabled."%_t
            ConverseAmmo.statusLabel.color = ColorRGB(0.6, 1.0, 0.6)
        end
    end

    local shafts = state.shafts or {}
    ConverseAmmo.checkboxToShaft = {}

    for r = 1, ConverseAmmo.maxRows do
        local row = ConverseAmmo.rows[r]
        local shaft = shafts[r]
        if shaft then
            row.label.caption = "Shaft ${i}   (${n} loaded)"%_t % { i = shaft.index + 1, n = shaft.num }
            row.checkBox.checked = shaft.conserve or state.conserveAll
            ConverseAmmo.checkboxToShaft[row.checkBox.index] = shaft.index
            row.label:show()
            row.checkBox:show()
        else
            row.label:hide()
            row.checkBox:hide()
        end
    end

    if ConverseAmmo.emptyLabel then
        if #shafts == 0 then
            ConverseAmmo.emptyLabel:show()
        else
            ConverseAmmo.emptyLabel:hide()
        end
    end

    ConverseAmmo.updatingUI = false
end

function ConverseAmmo.onDisableTorpedoesPressed()
    invokeServerFunction("setConserveAll", true)
end

function ConverseAmmo.onEnableTorpedoesPressed()
    invokeServerFunction("setConserveAll", false)
end

function ConverseAmmo.onSlotConserveChecked(checkBox, checked)
    if ConverseAmmo.updatingUI then return end

    local shaftIndex = ConverseAmmo.checkboxToShaft[checkBox.index]
    if shaftIndex == nil then return end

    invokeServerFunction("setSlotConserve", shaftIndex, checked)
end
