-- Conserve Ammo mod merge.
-- Merged onto vanilla data/scripts/player/map/mapcommands.lua: vanilla runs first, this
-- code is appended into the same chunk, so it can see the file-local `orders`,
-- `OrderButtonType`, `shipList` and the `MapCommands` namespace. We add two order buttons
-- to the tactical map command bar that toggle each selected ship's ship-wide torpedo flag.
-- Everything is guarded/pcall-wrapped so a failure can never break the galaxy map.
if onClient() and orders and OrderButtonType and shipList and MapCommands then
    pcall(function()
        OrderButtonType.ConserveTorpedoesDisable = 20001
        OrderButtonType.ConserveTorpedoesEnable = 20002

        table.insert(orders, {
            tooltip = "Disable Torpedoes (Conserve Ammo)"%_t,
            icon = "data/textures/icons/cancel.png",
            callback = "onConverseAmmoDisablePressed",
            type = OrderButtonType.ConserveTorpedoesDisable,
        })
        table.insert(orders, {
            tooltip = "Enable Torpedoes"%_t,
            icon = "data/textures/icons/missile-swarm.png",
            callback = "onConverseAmmoEnablePressed",
            type = OrderButtonType.ConserveTorpedoesEnable,
        })

        function MapCommands.converseAmmoCommandSelected(value)
            local remoteNotLoaded = "That sector isn't loaded yet."%_t
            for _, portrait in pairs(shipList.craftPortraits) do
                if portrait.portrait.selected and portrait.portrait.available then
                    invokeEntityFunction(portrait.coordinates.x, portrait.coordinates.y, remoteNotLoaded,
                        {faction = portrait.owner, name = portrait.name},
                        "data/scripts/entity/converseammo.lua", "setConserveAll", value)
                end
            end
        end

        function MapCommands.onConverseAmmoDisablePressed()
            MapCommands.converseAmmoCommandSelected(true)
        end

        function MapCommands.onConverseAmmoEnablePressed()
            MapCommands.converseAmmoCommandSelected(false)
        end
    end)
end
