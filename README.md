# ResourceGlow

ResourceGlow adds a resource-colored glow that grows and brightens as your resource fills or chosen abilities become usable. The glow follows your active power type, including when a druid changes form.

## Configure

Open **Esc > Options > AddOns > ResourceGlow**, or type `/rg`. Changes apply immediately. The preview labels its current tier in the top-right corner. Click a tier to keep it on screen, or choose **Cycle** to show each tier for five seconds.

- Set up to three spell names or IDs on each of the **Energy**, **Mana**, and **Rage** tabs. Empty slots activate at their displayed resource percentages.
- Choose **Up**, **Down**, **Left**, or **Right** to direct the glow and sparks.
- Under **Show glow**, choose combat, an attackable target, either, both, or always. New installs show the glow in combat or whenever you have an attackable target selected.
- Set **Opacity** from 0% to 100%. Choose a custom glow color or select **Use resource color** to restore the automatic colors.
- Set the width and height, or click **Move / Resize** to drag the glow or its lower-right handle. Click **Done** to lock it in place.
- **Pin to top of Personal Resource Display** lets the glow follow the top visible PRD bar, including when a form change adds or removes bars. The glow is slightly wider than the PRD and appears when the PRD is visible.
- Open **Profiles** under ResourceGlow to save a named snapshot or load an existing one. Profiles are shared across characters on your account. Load a snapshot, try changes, and choose **Update profile** when you want to save over it.

The highest active breakpoint sets the tier. The glow grows with the resource bar when a slot is empty, with a short glow at low resource. A ready spell can raise it to the height of its tier. Higher tiers ripple faster and emit more particles. Rising through 33%, 66%, or 100% releases one, two, or three full-size arcs with one faint echo.

Energy sparks shoot out in a wide cone from near the center of the source edge. Small Mana stars rise quickly, drift outward with a slight sway, and flash in brief twinkles. Short Rage lightning bolts flash along paths that fan out from the center of the glow's base. Other power types use their resource color at idle brightness.

## Compatibility

Built against the WoW Forever `1.60.1.71309` UI/API source, with interface version `16001` and modern `C_Spell` APIs. The interface number and API may change with client updates. When WoW restricts the resource percentage, the client blends the animated tiers and controls which waves are visible. Spell slots use the spell readiness that WoW exposes.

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
