# ResourceGlow

ResourceGlow adds a resource-colored glow that grows and brightens as your resource fills. The glow follows your active power type, including when a druid changes form.

## Configure

Open **Esc > Options > AddOns > ResourceGlow**, or type `/rg`. Changes apply immediately. The preview labels its current level in the top-right corner. Click a tier to keep it on screen, or choose **Cycle** to show each tier for 2.5 seconds. Use **90%** to compare near-full power with **100%**.

- Choose **Up**, **Down**, **Left**, or **Right** to direct the glow and sparks.
- Under **Show glow**, choose combat, an attackable target, either, both, or always. New installs show the glow in combat or whenever you have an attackable target selected.
- Set **Opacity** from 0% to 100%. Choose a custom glow color or select **Use resource color** to restore the automatic colors.
- Under **Shape**, choose **Flat base** or **Natural** for a rounded base. Both work with pinned and free-floating positioning.
- Under **Resource number**, show your current power as a percent or a value. The number sits just above the PRD when pinned and lower in the glow when free-floating. Choose whether to show the percent sign, and set the typeface, size, and drop shadow.
- Set the width and height with sliders or numeric fields, or click **Move / Resize** to drag the glow or its lower-right handle. Click **Done** to lock it in place.
- **Pin to top of Personal Resource Display** is on by default for new setups. The glow follows the top visible PRD bar, including when a form change adds or removes bars. It is slightly wider than the PRD and appears when the PRD is visible. Pinned mode defaults to a height of 75 and saves its height separately.
- Turn **Enable bursts** on or off. On the **Energy**, **Mana**, and **Rage** tabs, enter a spell name or ID in **Burst 1**, **Burst 2**, or **Burst 3** to fire when you gain enough resource to pay its minimum cost. Empty slots use 33%, 66%, and 100% respectively. If one gain crosses several breakpoints, the highest cost crossed fires. Equal costs use the higher-numbered slot.
- Open **Profiles** under ResourceGlow to save a named snapshot or load an existing one. Profiles are shared across characters on your account. Load a snapshot, try changes, and choose **Update profile** when you want to save over it.

Glow height, brightness, and particle activity follow your resource percentage, with a short glow at low resource. Burst slots release one, two, or three full-size arcs with one faint echo. The preview shows the default percentages.

Energy sparks shoot out in a wide cone from near the center of the source edge. Small Mana stars rise quickly, drift outward with a slight sway, and flash in brief twinkles. Short Rage lightning bolts flash along paths that fan out from the center of the glow's base.

At 100% power, the glow emits extra particles. In combat, a faint double pulse continues until you spend power or leave combat.

## Compatibility

Built against the WoW Forever `1.60.1.71309` UI/API source, with interface version `16001` and modern `C_Spell` APIs. The interface number and API may change with client updates. When WoW restricts the resource percentage, the client blends the animated tiers and controls which waves are visible. A spell-cost burst requires a readable cost and maximum resource for the selected power type.

## Install

Copy the `ResourceGlow` folder into `_forever_/Interface/AddOns/ResourceGlow`, or install the release ZIP with a compatible addon manager. Enable ResourceGlow at character select, then type `/rg`.

## Development

Requires Python 3.11+ for packaging and validation. A Lua 5.1 compiler (`luac5.1`) is used for syntax checks when available.

```sh
python scripts/validate.py
python scripts/build.py
```

Run `python scripts/generate_textures.py` to regenerate the bundled effect textures after editing their shapes.

GitHub Actions checks changes and builds the same archive as `scripts/build.py`. Add the numeric CurseForge project ID as the repository Actions variable `CURSEFORGE_PROJECT_ID` and an author API token as the `CF_API_TOKEN` Actions secret. Keep CurseForge's native packager disabled to avoid duplicate uploads.

Push a `vX.Y.Z` tag matching the TOC and changelog to publish to CurseForge. Branch pushes and manual runs validate and package without publishing. Check the Actions run and CurseForge's Files page for the upload and review status.
