# Forever Next Shot

Forever Next Shot is a Hunter addon for **WoW Forever**. It puts shot cooldowns, missing debuffs, and specialization reminders together in a movable HUD so you can see what’s ready while watching your target.

| Beast Mastery | Marksmanship |
| :---: | :---: |
| ![Summon Hawk and Aimed Shot with two Hawk timers](docs/images/beast-mastery.png) | ![Arcane Shot and Aimed Shot with a Sniper Shot timer](docs/images/marksmanship.png) |
| The two Hawks have **4 s** and **10 s** left. | Sniper Shot is ready in **8 s**. |

With **Arcane Shot with two Hawks** enabled, the Hawk icon switches to Arcane Shot when both Hawks are active and there’s time to fit in a shot before the first Hawk expires. After you fire Arcane Shot, the icon returns to Summon Hawk.

## V2 playtest

Both profiles share one cooldown badge. When two cooldowns are ready, a gold diagonal separates the first (upper left) from the second (lower right). A single ready ability uses the full badge. The order is Bestial Wrath, Rapid Fire, upper trinket, then lower trinket. Holding one cooldown leaves the second visible. Holding two can still hide a third. If nothing is ready, a dim icon counts down the last three seconds of the next readable cooldown. The warning means **coming up**, not a prompt to wait. Toggle either feature separately under **Cooldowns**.

In Marksmanship, Arcane and Aimed stay in place with Sniper below. A global cooldown alone shows a swipe without countdown digits. Sniper only shows **Ready** when the addon can verify readiness and the shot is usable.

In **Beast Mastery ? Abilities**, use **Hawk grace period** to choose how much an Arcane Shot may delay the next Hawk refresh. Choose **0 s** for strict timing, **0.5 s** for a small allowance, or **1 s** for the original behavior. This only affects **Arcane Shot with two Hawks**.

## Installation

1. Download the repository ZIP and extract it.
2. Rename the folder containing `ForeverNextShot.toc` to `ForeverNextShot`.
3. Copy that folder into `World of Warcraft\_forever_\Interface\AddOns\`.
4. Start the game and enable **Forever Next Shot** in the AddOns menu. Log in on a Hunter.

Check that the files sit directly inside the addon folder. The required libraries are included.

```text
AddOns/
└── ForeverNextShot/
    ├── ForeverNextShot.toc
    ├── ForeverNextShot.lua
    ├── StingBubble.tga
    ├── ManaPool.tga
    └── Libs/
```

## First setup

1. Type **`/fns`** or click the minimap button to open settings outside combat.
2. Drag the HUD preview into position. Drag its corner to resize it, or use the slider under **Appearance**.
3. Choose **Lock HUD position** under **General** to prevent accidental movement after you close settings.
4. Close settings and select a living hostile target to see the live HUD.

Changes save automatically. The preview pauses during combat so you can keep using the live HUD.

### Editing a specialization

**Editing profile** selects the settings you’re changing. **Active HUD** shows which profile you’re playing with. In the first screenshot, you’re editing Beast Mastery while Marksmanship stays active.

**Beast Mastery** — Choose whether to show Summon Hawk and switch to Arcane Shot when two Hawks are active.

![Beast Mastery abilities with Summon Hawk, Aimed Shot, and Arcane Shot with two Hawks enabled](docs/images/beast-mastery-settings.png)

**Marksmanship** — Choose which shots to show and whether to display the Sniper Shot cooldown.

![Marksmanship abilities with Arcane Shot, Aimed Shot, and the Sniper Shot cooldown enabled](docs/images/editing-profile.png)

By default, the addon checks whether you know Summon Hawk or Sniper Shot. If you know both or neither, it keeps the last active profile. To choose manually, turn off **General → Auto-detect specialization**, select the other profile, and click **Use … for gameplay**. Turn auto-detection back on to resume automatic switching.

## Reading the HUD

Open `/fns` outside combat and switch **Editing profile** to compare the sample timers beneath the two large icons.

In both previews above, the timers below Aimed Shot show **1:23** for Hunter’s Mark and **9 s** for Serpent Sting.

The preview shows both reminder colors so you can see how they fit around the icons. During gameplay, look for **red along the top** for Hunter’s Mark and **green along the bottom** for Serpent Sting when both are missing.

| Indicator | Meaning |
| --- | --- |
| Red glow | The addon thinks your target is missing Hunter’s Mark. |
| Green glow with bubbles | The addon thinks your target is missing your Serpent Sting. |
| Muted shot colors with a countdown | The shot is on cooldown. |
| Grayscale shot | You’re too close or too far away. This takes priority over low mana. |
| Blue shot with a wave at the bottom | You need more mana for this shot. The wave stays at a fixed height. |
| Mark and Sting timers | Estimated or reported time remaining on your target. |
| Buff reminders | Trueshot Aura or Aspect of the Hawk needs attention. |

Under **Cooldowns**, choose which ready abilities and items to show, including Bestial Wrath, Rapid Fire, on-use trinkets, and traps. Under **Auras**, you can turn off either debuff reminder independently or hide the timers while keeping the glows.

## Slash commands

| Command | Action |
| --- | --- |
| `/fns` or `/fns settings` | Open or close settings. |
| `/fns mm` or `/fns bm` | Switch the active HUD manually and disable auto-detection. |
| `/fns move` | Enter or leave positioning mode outside combat. |
| `/fns lock` or `/fns unlock` | Lock or unlock the HUD position. |
| `/fns size 64` | Set the icon size. Valid sizes range from 24 to 200. |
| `/fns labels` | Toggle shot names below the icons. |
| `/fns combat` | Toggle combat-only visibility. |
| `/fns minimap` | Toggle the minimap button. |
| `/fns grace` | Show the BM Hawk timing allowance. Use `/fns grace 0`, `/fns grace 0.5`, or `/fns grace 1` for strict, half-second, or original one-second timing. |
| `/fns cds` or `/fns why` | Inspect cooldown eligibility or the active shot display. |
| `/fns hm` or `/fns ss` | Toggle the Hunter’s Mark or Serpent Sting reminder. |
| `/fns history` | Show the latest 12 combat entries even without a target. Use `/fns history 2` for the preceding page. |
| `/fns reset` | Restore the default HUD position and clear tracked timers. Saved preferences stay intact. |

## Troubleshooting

**Why can’t I see the HUD?**

Check that you’re on a Hunter with a living, attackable target. To see the HUD before pulling, enable **General → Show outside combat**. If the HUD is off-screen, use `/fns reset`.

**Why does a debuff look missing after I switch targets?**

Hunter’s Mark counts from any hunter. Serpent Sting counts only from you. If the game blocks aura scans and the addon has no information for a debuff, its status is **unknown**. Its glow stays off while the addon retries. A recorded removal or an expired timer can still trigger a reminder.

The addon uses Blizzard’s countdown when available. The HUD displays estimated and confirmed times in the same format. If you first see another hunter’s Mark with its duration hidden, the estimate can start at two minutes even if the Mark is older. The addon can restore timers when you return to a target with a stable target ID. Use `/fns debuffs` to check each debuff’s status.

**Why do I see two sets of Hawk timers?**

In the Beast Mastery profile, **Appearance → Hawk timers** controls the addon’s timers. **Hide Blizzard Hawk row** controls the game’s summon display separately. If the game protects that display during combat, the addon waits until combat ends to hide it.

For Mark or Sting problems, run `/fns history` after combat and share a screenshot. The addon silently keeps the last 96 entries across pulls until you reload or log out. Times are in seconds. T numbers identify tracked targets and ? numbers indicate an unknown target ID. In and out refer to Sting range. Line of sight is unknown. A tilde (~) means estimated seconds and an equals sign (=) means confirmed seconds. Missing means the addon has no active timer.

When reporting a problem, include your specialization, what happened, and the output of `/fns why`. For buff or cooldown issues, include `/fns buffs` or `/fns cds` as well.

## Credits

Forever Next Shot bundles LibStub, CallbackHandler-1.0, LibDataBroker-1.1, and LibDBIcon-1.0. See the [library credits and license information](Libs/README.md).
