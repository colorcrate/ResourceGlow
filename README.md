# ResourceGlow

ResourceGlow adds a living, resource-colored glow to the screen. Its brightness rises as up to three chosen abilities become castable. It reads the player’s current power type, so a druid’s glow changes with their form.

## Configure

Open **Esc > Options > AddOns > ResourceGlow**, or type `/rg`. Changes apply immediately. The live preview shows each brightness tier for five seconds and labels it in the top-right corner.

- Set up to three spell names or IDs on each of the **Energy**, **Mana**, and **Rage** tabs. The glow uses the tab for your current power type.
- Choose **Up**, **Down**, **Left**, or **Right** to direct the glow and sparks.
- Under **Show glow**, choose combat, an attackable target, either, both, or always. New installs show the glow in combat or whenever you have an attackable target selected.
- Set **Opacity** from 0% to 100%. Choose a custom glow color or select **Use resource color** to restore the automatic colors.
- Set the width and height, or click **Move / Resize** to drag the glow or its lower-right handle. Click **Done** to lock it in place.
- Open **Profiles** under ResourceGlow to save a named snapshot or load an existing one. Profiles are shared across characters on your account. Load a snapshot, try changes, and choose **Update profile** when you want to save over it.

The glow stays visible when no configured ability is ready. The highest usable breakpoint sets the brightness boost. Rising to a higher tier produces a flash and a spray of embers, with larger bursts at higher tiers.
Leave the **Energy** tab's **100%** slot empty to get the full boost when your energy bar fills. The full Energy boost starts with a brief lightning burst in the selected direction.

The glow ripples softly at the edges, with brighter and dimmer patches drifting through it. Embers follow the selected direction. Mana drifts steadily, energy flickers quickly, and rage surges with heavier embers. Other power types use their resource color at idle brightness.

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

Run `python scripts/generate_textures.py` to regenerate the bundled effect textures after editing their shapes.

The release ZIP is written to `dist/ResourceGlow-<version>.zip`. Development scripts and Git files are excluded from the package. GitHub Actions checks changes, verifies tagged versions, and builds the same deterministic archive. To enable CurseForge uploads after the project is approved, add the numeric project ID as the repository Actions variable `CURSEFORGE_PROJECT_ID` and add an author API token as the `CF_API_TOKEN` Actions secret. Disable CurseForge's native automatic packager to prevent duplicate files.
