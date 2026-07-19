meta =
{
    id = "converseammo",
    name = "ConserveAmmo",
    title = "Conserve Ammo",
    type = "mod",
    description = [[Conserve your torpedoes. Adds a "Conserve Ammo" tab to a ship's interaction menu where you can toggle torpedo usage on/off for each individual torpedo shaft. Also adds two orders - "Disable Torpedoes" and "Enable Torpedoes" - available in the interaction menu and on the tactical galaxy map command bar, which flip a separate ship-wide flag to hold or resume torpedo fire.

Conserved shafts are kept empty (their torpedoes are moved safely into torpedo storage and restored when re-enabled), so nothing is ever wasted. Applies to player- and alliance-owned ships.]],
    authors = {"lburton"},
    version = "0.1",
    dependencies = {
        {id = "Avorion", max = "2.5.13"}
    },
    serverSideOnly = false,
    clientSideOnly = false,
    saveGameAltering = true,
}
