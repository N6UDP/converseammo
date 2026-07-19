-- Conserve Ammo mod merge.
-- This file is merged onto vanilla data/scripts/lib/defaultscripts.lua: vanilla runs
-- first and defines AddDefaultShipScripts, then this code is appended. We wrap the
-- original so every ship also gets the conserve-ammo controller. The controller
-- terminates itself on non-player/alliance ships, so this is cheap for NPCs.
-- Guarded so it no-ops if this file is ever loaded as a standalone chunk.
if AddDefaultShipScripts then
    local converseAmmo_originalAddDefaultShipScripts = AddDefaultShipScripts

    function AddDefaultShipScripts(ship)
        converseAmmo_originalAddDefaultShipScripts(ship)

        if valid(ship) then
            ship:addScriptOnce("data/scripts/entity/converseammo.lua")
        end
    end
end
