-- Conserve Ammo mod merge.
-- Merged onto vanilla data/scripts/entity/transfercrewgoods.lua, which is attached to
-- every ship and station and whose initialize() re-runs every time the entity is loaded
-- into a sector. We use it to attach the conserve-ammo controller to EXISTING ships too
-- (AddDefaultShipScripts only fires when a ship is first created, so it would miss the
-- player's current fleet). pcall-guarded so it can never break ship loading.
if onServer() and TransferCrewGoods then
    local converseAmmo_originalInitialize = TransferCrewGoods.initialize

    function TransferCrewGoods.initialize(...)
        if converseAmmo_originalInitialize then
            converseAmmo_originalInitialize(...)
        end

        pcall(function()
            local entity = Entity()
            if not entity then return end
            if entity.type ~= EntityType.Ship then return end
            if not entity:hasComponent(ComponentType.TorpedoLauncher) then return end

            local faction = Faction(entity.factionIndex)
            if faction and (faction.isPlayer or faction.isAlliance) then
                entity:addScriptOnce("data/scripts/entity/converseammo.lua")
            end
        end)
    end
end
