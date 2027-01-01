# <img src="docs/images/forever-next-shot.png" width="48" height="48" alt=""> Forever Next Shot

Forever Next Shot is a Hunter addon for **WoW Forever**. It puts shot cooldowns, missing debuffs, and specialization reminders together in a movable HUD so you can see what’s ready while watching your target.

| Beast Mastery | Marksmanship |
| :---: | :---: |
| ![Summon Hawk on the left and Aimed Shot on the right, with two Hawk timers below](docs/images/beast-mastery.png) | ![Aimed Shot on the left and Arcane Shot on the right, with Sniper Shot’s cooldown below Aimed](docs/images/marksmanship.png) |
| The two Hawks have **4 s** and **10 s** left. | Sniper Shot will be ready in **8 s**. |

## How the shots change

**Beast Mastery** keeps Aimed Shot on the right. With **Arcane Shot with two Hawks** enabled, the left icon switches from Summon Hawk to Arcane Shot when both Hawks are active and there’s time to fire before the first Hawk expires. After you fire Arcane Shot, Summon Hawk returns.

Under **Abilities → Hawk grace period**, choose how much Arcane Shot may delay the next Hawk refresh. The options are **0 s**, **0.5 s**, and **1 s** (default).

**Marksmanship** keeps Arcane Shot on the right. Sniper Shot takes the left tile during its cast, even when Aimed Shot is ready. Outside a cast, Sniper takes the left tile while Aimed Shot is on cooldown and Sniper is ready. Outside a Sniper cast, Aimed returns as soon as it’s ready or when both shots are cooling down. The smaller icon below the left tile shows the other shot only while it’s on cooldown. The global cooldown alone never changes priority. If Aimed is hidden, Sniper keeps the left tile.

While casting Aimed Shot or Sniper Shot, the spinner follows the cast, including any delays. It returns to normal cooldown timing when the cast ends.

## Cooldowns and buff reminders

Both profiles share one cooldown badge. When two cooldowns are ready, a gold diagonal separates the first (upper left) from the second (lower right). Priority is Bestial Wrath, Rapid Fire, upper trinket, then lower trinket. When one is ready, the next readable cooldown can count down in the spare half for its last three seconds. The ready half stays bright and the upcoming half is dim. Two ready cooldowns take priority over a warning. When nothing is ready, the warning uses the whole badge. Toggle the split and warning separately under **Cooldowns**.

**Auras > Quiet Hawk during Cheetah** is on by default for both profiles. While Aspect of the Cheetah is active, only the missing Hawk reminder is muted. Missing Trueshot still appears in the upper left when the HUD is visible. When Cheetah ends, Hawk reminders resume. Turn this off to keep a prompt to switch back.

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
    ├── ForeverNextShot.tga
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

Use **Editing profile** to preview either specialization and choose its shots under **Abilities**. **Active HUD** shows which profile you’re playing with.

By default, the addon checks whether you know Summon Hawk or Sniper Shot. If you know both or neither, it keeps the last active profile. To choose manually, turn off **General → Auto-detect specialization**, select the other profile, and click **Use … for gameplay**. Turn auto-detection back on to resume automatic switching.

## Reading the HUD

The screenshots show the settings preview, which displays sample timers and missing-debuff reminders together. In both examples, the timers below the right tile show **1:23** for Hunter’s Mark and **9 s** for Serpent Sting.

During combat, a red upper glow and green lower glow with droplets mean both debuffs are missing. When only one is missing, its color fills the whole glow at a softer intensity. Square mode uses the same cues around the entire tracker.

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

Hunter’s Mark counts from any hunter. Serpent Sting counts only from you. If the game blocks aura scans and the addon has no information for a debuff, its status is **unknown**. Its glow appears while the addon retries. Returning to a target with an active timer keeps that reminder hidden if the game provides a stable target ID. If the ID is hidden, switching back may show the reminder again.

The HUD displays estimated and confirmed times in the same format. If you first see another hunter’s Mark with its duration hidden, the estimate can start at two minutes even if the Mark is older. The addon can restore timers when you return to a target with a stable target ID. Use `/fns debuffs` to check each debuff’s status.

**What happens if I reload during combat?**

The addon uses the last spell ranks saved for that character. Without a saved scan, successful casts can restore individual shots. The addon checks your spellbook again when combat ends.

**Why do I see two sets of Hawk timers?**

In the Beast Mastery profile, **Appearance → Hawk timers** controls the addon’s timers. **Hide Blizzard Hawk row** controls the game’s summon display separately. If the game protects that display during combat, the addon waits until combat ends to hide it.

For Mark or Sting problems, run `/fns history` after combat and share a screenshot. The addon silently keeps the last 96 entries across pulls until you reload or log out. Times are in seconds. T numbers identify tracked targets and ? numbers indicate an unknown target ID. In and out refer to Sting range. Line of sight is unknown. A tilde (~) means estimated seconds and an equals sign (=) means confirmed seconds. Missing means the addon has no active timer.

When reporting a problem, include your specialization, what happened, and the output of `/fns why`. For buff or cooldown issues, include `/fns buffs` or `/fns cds` as well.

## License and credits

Forever Next Shot is licensed under the [MIT License](LICENSE). Bundled libraries retain their own licenses.

Forever Next Shot bundles LibStub, CallbackHandler-1.0, LibDataBroker-1.1, and LibDBIcon-1.0. See the [library credits and license information](Libs/README.md).
