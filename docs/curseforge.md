# Forever Next Shot

## Summary

Track Hunter shots, cast progress, and missing debuffs in a movable HUD for Marksmanship and Beast Mastery in WoW Forever.

## Description

**Forever Next Shot** keeps your shot timers close to your target so you can see what’s ready without looking down at your action bars. The HUD adapts to your Hunter specialization.

### Marksmanship

![Marksmanship HUD preview with Aimed Shot, Arcane Shot, and the Sniper Shot timer](https://raw.githubusercontent.com/david3200/forever-next-shot/master/docs/images/marksmanship.png)

Arcane Shot stays on the right. On the left, Sniper Shot takes Aimed Shot’s place when Aimed is cooling down and Sniper is ready. A smaller timer below shows how long the other shot has left.

Start casting Sniper Shot while Aimed is ready and the icon switches to Sniper for the cast. For both shots, the spinner follows your cast progress, including delays. When the cast ends, the HUD returns to normal cooldown tracking.

### Beast Mastery

![Beast Mastery HUD preview with Summon Hawk, Aimed Shot, and two active Hawk timers](https://raw.githubusercontent.com/david3200/forever-next-shot/master/docs/images/beast-mastery.png)

Track Summon Hawk on the left and Aimed Shot on the right. Separate timers show how much time each Hawk has left. Enable **Arcane Shot with two Hawks** to see when you can fit in Arcane Shot before the next Hawk refresh. Choose how much delay you’re comfortable with, from zero to one second.

### Shared features

- Spot a missing Hunter’s Mark by its red glow or a missing Serpent Sting by its green glow. When both are missing, you’ll see both colors.
- Track Bestial Wrath, Rapid Fire, and trinkets in one badge that splits when two cooldowns are ready.
- Move and resize the HUD, choose round or square icons, and customize each specialization separately.
- Switch profiles automatically or choose one manually.

### Getting started

For a manual install, extract the release ZIP into `World of Warcraft\_forever_\Interface\AddOns\`. The ZIP includes the required libraries.

1. Log in on your Hunter. Outside combat, type **`/fns`** or click the minimap button.
2. Drag the preview into place and resize it using the corner handle.
3. Close settings and select a living hostile target to see the live HUD.

Settings save automatically.
