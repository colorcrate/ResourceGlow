# ResourceGlow

ResourceGlow adds a living, resource-colored glow to the screen. Its brightness rises as up to three chosen abilities become castable. It reads the player’s current power type, so a druid’s glow changes with their form.

## Configure

Type `/rg` in game to open the options.

- Enter up to three spell names or spell IDs in ascending readiness order. The third slot is the strongest breakpoint.
- Choose a glow direction and whether it appears always or only in combat.
- Set width and height, or turn on **Move / Size** and drag the glow or its lower-right handle.
- Save settings. Your choices are stored per account.

With no configured ability ready, a low ember remains visible. The first, second, and third ready breakpoints raise the glow to about 33%, 66%, and 100% intensity. Breakpoints are ranked by slot, so a ready third spell sets the strongest level even if earlier spells are unavailable.

The visual uses layered in-game textures, a directional color field, drifting sparks, and a pulsing core. Resource color follows the player’s active power type: mana blue, energy gold, rage red, with distinct colors for other supported power types. Mana drifts steadily, energy flickers quickly, and rage surges with heavier embers.

## Compatibility

Built against the WoW Forever `1.60.1.71309` UI/API source, with interface version `16001` and modern `C_Spell` APIs. The interface number and API may change with client updates. Ability castability can be restricted by the client in some situations; when its result is secret or unavailable, ResourceGlow safely treats it as not ready.

## Install

Copy the `ResourceGlow` folder into `_forever_/Interface/AddOns/ResourceGlow`, or install the release ZIP with a compatible addon manager. Enable ResourceGlow at character select, then type `/rg`.

## Development

Requires Python 3.11+ for packaging and validation. A Lua 5.1 compiler (`luac5.1`) is used for syntax checks when available.

```sh
python scripts/validate.py
python scripts/build.py
```

The release ZIP is written to `dist/ResourceGlow-<version>.zip`. Development scripts and Git files are excluded from the package. GitHub Actions checks changes, verifies tagged versions, and builds the same deterministic archive. To enable CurseForge uploads after the project is approved, add the numeric project ID as the repository Actions variable `CURSEFORGE_PROJECT_ID` and add an author API token as the `CF_API_TOKEN` Actions secret. Disable CurseForge's native automatic packager to prevent duplicate files.
