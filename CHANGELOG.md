# Release notes

## 0.4.24

- bugfix: The flame flows continuously through a longer sequence at its usual pace.

## 0.4.23

- Added width and height sliders alongside the numeric fields. Both update the glow as you adjust them.

## 0.4.22

- bugfix: The ResourceGlow icon appears in Esc > AddOns, where you enable or disable addons. The options sidebar uses the plain addon name.

## 0.4.21

- Added a blue arc icon beside ResourceGlow in the AddOns menu and settings sidebar.

## 0.4.20

- Energy, Mana, and Rage bursts send out a small spray of varied sparkles along with their arcs.

## 0.4.19

- The resource number sits lower in the glow and just above the bar when pinned. Its tint is closer to the glow color, with a little transparency.
- The extra Rage bolts at full power are slightly smaller.

## 0.4.18

- Rage bolts are larger and more frequent at every level. Some shoot almost sideways.
- Added an optional centered resource number with percent or value formats, a percent sign toggle, typeface, size, and drop shadow.

## 0.4.17

- Added a 90% preview button for comparing near-full power with 100%.

## 0.4.16

- Full power has more particles and a faint heartbeat arc during combat.

## 0.4.15

- At 100% power, extra particles spawn about half as often as the regular ones and are larger, brighter, and travel farther.

## 0.4.14

- Restored the 0.4.4 flame and its original pace. The animation occasionally crosses into a matching reflected pose to vary the flicker.

## 0.4.13

- A single flame tip bends and flickers above the steady base. The glow moves faster, with a longer sequence at full power.

## 0.4.12

- bugfix: The bright core stays steady as the gradient changes frames.
- Flowing streaks rise into a taller, flame-like crest while the base stays connected.

## 0.4.11

- bugfix: The gradient moves as one continuous shape with a more varied crest and no visible stop or reversal.
- Rage lightning is slightly brighter, especially on its second flash.

## 0.4.10

- bugfix: The gradient has independently rising and fading crests, removing the visible pauses and reversals.
- Rage lightning has a wider range of sizes. Some bolts last a little longer or change shape on their second flash.

## 0.4.9

- Appearance offers a flat or naturally rounded base in both pinned and free-floating modes.

## 0.4.8

- The glow defaults to a height of 75 when pinned to the Personal Resource Display. Pinned and free-floating heights are saved separately.

## 0.4.7

- Rage lightning fans out at a slightly wider angle.

## 0.4.6

- The live preview advances to the next tier every 2.5 seconds.

## 0.4.5

- Settings are grouped into Appearance, Position, and Burst breakpoint abilities. New setups pin to the Personal Resource Display by default.
- The glow follows resource percentage. Each burst slot can fire at its ability's power cost, and bursts can be turned off entirely.
- The gradient uses more varied shapes and changes pace as it animates.

## 0.4.4

- All three tiers send out full-size, brighter waves. The 33%, 66%, and 100% bursts have one, two, and three arcs respectively, each followed by one faint echo.
- Energy sparks are smaller and faster, fade sooner, and fly in a wider cone. Rage bolts fan out wider and flash a little brighter.
- The free-floating glow has a softer, rounder base at every tier.

## 0.4.3

- The glow tapers, fades before its tip, and sits flush on the Personal Resource Display when pointing up.
- Rage has fewer lightning flashes that fan out from the center. Smaller Mana stars drift outward and twinkle more sharply.
- Energy sparks launch from near the center and spread into a wider cone.
- bugfix: Empty breakpoints send out a wave when power rises through 33%, 66%, or 100%, including when the client restricts power values.

## 0.4.2

- bugfix: The live glow uses its animated gradients and particles when WoW restricts the resource percentage.

## 0.4.1

- Mana stars are smaller and rise faster with less sway and a sharper twinkle.
- Energy sparks fan out from a narrow origin. Rage uses short, varied sparks of lightning that flash in place and creep a few pixels.
- Tier increases send out a rounded wave of light with two fading echoes.
- bugfix: Automatic resource fill follows Energy, Rage, and Mana when WoW restricts their numeric values, including while pinned to the PRD.

## 0.4.0

- Each brightness tier has its own glow height, ripple speed, and particle activity. Full brightness is taller and more opaque.
- Empty breakpoints use the matching percentage of Energy, Mana, or Rage, and the glow grows with the resource.
- Energy has bright bubbles, Mana has swaying stars, and Rage has quick lightning. Particles start at the glow's source edge at uneven intervals.
- The preview can cycle automatically or stay at any chosen tier.
- Added a pin that follows the top visible bar of the Personal Resource Display as its layout changes.

## 0.3.0

- Added an opacity slider and a custom glow color, both saved with profiles.
- The live preview cycles through the four labeled brightness tiers every five seconds.
- Rising to a new tier adds a flash and a spray of embers. Higher tiers produce larger bursts.
- bugfix: Opening settings starts the preview at Idle even before a tier is set.

## 0.2.5

- The glow’s fading edge now ripples, with brighter and dimmer patches moving through the gradient.

## 0.2.4

- Added a brief directional lightning burst when the Energy glow reaches full brightness.

## 0.2.3

- An empty 100% Energy breakpoint now reaches full brightness when your energy bar fills.

## 0.2.2

- bugfix: Brightened the glow and embers, especially when no ability is ready.

## 0.2.1

- bugfix: The glow fades at the edges and stays brightest down the middle.
- Replaced sharp streaks with soft embers that drift and fade.

## 0.2.0

- Moved controls to Esc > Options > AddOns. Changes apply as you edit, with an animated preview.
- Added named profiles shared across characters on the account.
- Split breakpoint abilities into Energy, Mana, and Rage tabs.
- Added a direction dropdown and display rules for combat, an attackable target, either, or both.
- bugfix: The glow fills its configured width and height, and sparks stream in the selected direction.

## 0.1.0 — Initial project setup

- Added a configurable, animated resource glow with spell readiness breakpoints.
- Added controls for direction, display mode, position, and size.
- Added automatic resource color updates when changing forms.
