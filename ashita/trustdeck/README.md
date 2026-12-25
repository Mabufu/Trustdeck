# TrustDeck for Ashita v4

This test build uses Ashita v4's Lua, ImGui and FFXI resources. It targets the English retail client. Each character has separate profiles, theme, position, scale and summon delay.

## Install

1. Extract the ZIP into Ashita's `addons` folder. Check for `addons/trustdeck/trustdeck.lua` with the other Lua files beside it.
2. Log in and type `/addon load trustdeck`. The panel starts hidden. Type `/tdk` to open or close it.
3. Click **From party** to copy active trusts or **+ New** to build a lineup. Click the name to rename it. Choose **Save profile**, then **Summon**.

For automatic loading, add `/addon load trustdeck` to your Ashita startup script, typically `scripts/default.txt`. Use `/addon unload trustdeck` before updating. Keep the `data` folder.

## Bring over Windower profiles

With both add-ons unloaded, back up both data folders. Copy your character's `.txt` and `.theme` files from Windower's `addons/TrustDeck/data` into Ashita's `addons/trustdeck/data`. Create the destination folder if needed. The files use the same format and character IDs. Each loader keeps its own copy. Changes do not sync.

## First in-game check

Summon a familiar trust manually, then type `/tdk debug`. Check the name and count before using **From party**. Test a one-trust profile while standing idle outside combat in an area that allows trusts. Test **Dismiss all** only when you want all active trusts released.

## Choose a theme

Click **Themes** beside **Profiles**. Click a tile to preview the colors and header emblem. **Apply theme** saves the selection for the current character. **Cancel** or the top-right **X** discards the preview. Finish editing or summoning before opening the picker.

| Theme | Palette | Chat shortcut |
| --- | --- | --- |
| Original | Midnight and sea glass | `/tdk theme reset` |
| Crystal Blue | Cobalt and ice | `/tdk theme crystal blue` |
| San d'Oria | Crimson and royal gold | `/tdk theme sandoria` |
| Bastok | Gunmetal and copper | `/tdk theme bastok` |
| Windurst | Canopy green and moonlight | `/tdk theme windurst` |
| Jeuno | Orchid and pearl | `/tdk theme jeuno` |
| Chocobo | Sunflower and light parchment | `/tdk theme chocobo` |
| Shadow Lord | Obsidian and amethyst | `/tdk theme shadow lord` |

Named shortcuts apply immediately. Plain mode uses the chosen palette for text and label backgrounds. Your choice lives in `trustdeck/data/Character_ID.theme`, separate from your profiles. A new character or a missing theme file uses Original.

## Resize the panel

Use **−** and **+** beside **Scale** at the bottom right of the main panel. Each click changes the size by 10 percentage points, up to the available screen space. For an exact size, type `/tdk scale 125`. TrustDeck saves whole percentages from 70 to 200 per character and automatically fits the panel to the Ashita UI area. Type `/tdk scale reset` to return to 100%.

## Make a profile

- **From party** copies summoned trusts in party order, skipping other players. Review the lineup, click the name in the upper right to rename it, then click **Save profile**.
- **+ New** starts empty. Click names in the left list to add up to five learned trusts. Use the page arrows or mouse wheel to browse. Click the search field and type part of a name to filter. Punctuation and spaces are optional. For example, `korumoru` finds Koru-Moru.
- **Edit** opens the selected profile. **Use party** replaces the draft lineup with your current trusts. **Up** and **Dn** reorder the lineup. The **X** beside a trust removes it from the draft. **Cancel** discards changes. **Delete profile** asks for confirmation.

## Rename a profile

1. Click the profile name above the lineup on the main panel or in **Edit**. For a new profile, click its suggested name.
2. Close game chat and the Ashita console. A cursor and highlighted underline show when the name field has keyboard focus. Type a new name or use the on-screen keys. Use 1–18 letters, digits, spaces, hyphens or underscores. Physical keys use US keyboard positions. **Back** removes the last character, **Caps** switches case on the on-screen keyboard, and **Clear** starts over.
3. Press Enter or click **Done**, then click **Save profile**. Esc or **Cancel** in the name editor keeps the previous name.

TrustDeck temporarily blocks game keyboard controls while typing in the name or trust search field. Click outside the panel to return control to the game. After clicking away, click the field to resume typing. The on-screen keys still work with keyboard focus paused.

You can also type `/tdk rename Boss fights` in chat. From the main panel, the command saves the selected profile's new name immediately. While editing, it updates the draft until you click **Save profile**.

## Delete a profile

- **Chat and macros delete immediately without confirmation.** Use `/tdk delete` for the selected profile or `/tdk delete "Boss fights"` for a named profile. Both work with the panel hidden. In a macro, use `/tdk delete "Boss fights"`.
- **The GUI asks for confirmation.** Click **Delete** beside a profile name or **Delete profile** in the editor. Review the lineup, then choose **Delete profile** or **Cancel**.

Deleting a profile leaves your party unchanged. Finish editing or summoning before deleting from chat.

## Summon, switch or dismiss trusts

Stand still, idle and outside combat in an area where trusts are allowed. If you have other party members, you must be the party leader. Select a profile to summon or switch sets.

- **Summon** keeps everyone currently present. It casts only missing trusts, in saved order.
- **Switch set** lists the extra trusts it would dismiss. Confirm to dismiss those trusts and summon the missing ones. Matching trusts stay in their existing slots. To reproduce the exact saved party order, start with no trusts summoned.
- **Dismiss all** immediately starts dismissing your active trusts one at a time, without asking for confirmation. It works even if you have no saved profiles. Players and saved profiles are unaffected. No replacements are summoned. If the trust list changes unexpectedly or a trust cannot be verified, review the party and try again.
- **From chat**, `/tdk unsummon` starts dismissing all active trusts immediately, without a confirmation screen. It works with the panel hidden and requires no saved profile. You can also use `/tdk dismiss`. Both commands accept an optional `all`.
- **Stop summoning** or **Stop dismissing** cancels pending steps. A command already sent can still finish. Closing the panel leaves a running queue active. Zoning or logging out cancels it.

### Adjust the summon delay

The default minimum is **7 seconds between casts**. TrustDeck also waits at least **3 seconds after the previous trust joins**. It uses whichever time is later. For example, if a trust joins 6 seconds after casting, the next cast waits until at least 9 seconds after the first cast. The panel counts down to the next summon.

Use **–** and **+** beside **Delay** on the main panel while the queue is idle, or type `/tdk delay 9`. Whole seconds from 6 through 30 are supported. The setting is saved per character and applies to all profiles. If FFXI reports “Unable to cast spells at this time,” let the queue stop, increase the delay to 9 seconds, then click **Summon** to call the missing trusts.

### Party checks

TrustDeck checks learned spells, recasts, party space and the three-, four- or five-trust limit before starting. It waits for a party update after each command. If a trust does not join or leave within 12 seconds, it stops. Check the FFXI log for restrictions, interruptions or unavailable trusts, then click **Summon** again. Dismissals already completed cannot be undone automatically. There is no background resummoning.

## Macros

Use a single slash. For example, put `/tdk summon "Boss fights"` on a macro line to select a named profile, or `/tdk stop` to cancel pending actions.

## Chat shortcuts

| In-game command | Effect |
| --- | --- |
| `/tdk` | Toggle the panel |
| `/tdk reset` | Move the panel to the top left |
| `/tdk theme` | Open the theme picker |
| `/tdk theme list` | List themes and mark your saved choice with an asterisk |
| `/tdk theme Jeuno` | Apply and save Jeuno |
| `/tdk theme reset` | Restore Original |
| `/tdk scale` | Show the current display percentage |
| `/tdk scale 125` | Set the preferred panel size to 125% |
| `/tdk scale reset` | Restore the default 100% scale |
| `/tdk plain` | Toggle a text-only display with the same clickable controls for this session |
| `/tdk new` | Start a blank profile |
| `/tdk save` | Open a draft copied from your party |
| `/tdk save Boss fights` | Save the current trusts to a new profile named Boss fights |
| `/tdk list` | List profiles and mark the selected one |
| `/tdk rename Boss fights` | Rename the selected profile or set the current draft's name |
| `/tdk delete` | Immediately delete the selected profile |
| `/tdk delete Boss fights` | Immediately delete the named profile |
| `/tdk summon` | Summon the selected profile |
| `/tdk summon Boss fights` | Select and summon the named profile without dismissing anyone |
| `/tdk unsummon` or `/tdk dismiss` | Immediately start dismissing all active trusts, one at a time |
| `/tdk stop` | Stop pending summons and dismissals |
| `/tdk delay` | Show the current minimum time between casts |
| `/tdk delay 9` | Save a 9-second minimum for the current character |
| `/tdk debug` | Print the version, trust count and detection method for each occupied party slot locally |

You can use `/trustdeck` in place of `/tdk`. Finish or cancel an open draft before starting a different profile.

## Troubleshooting and backups

- If the panel is missing, try `/tdk reset`. The panel uses 554 × 426 Ashita UI pixels at 100%.
- If names show in `/tdk debug` but are missing in the panel, try `/tdk plain`. This removes the panel graphics and gives each label its own background. Repeat the command to restore the standard panel.
- If trusts are missing, use `/tdk debug` with them active. The output is local and omits player names and IDs. When reporting a problem, include the output and which trusts you expected. Update Ashita's resources if the spell count is zero.
- The panel shows your current lineup when you have no saved profiles. With saved profiles, **From party** previews the whole lineup. If a slot is marked **Unverified**, review it before saving. Unique names can match while the NPC data loads, but TrustDeck will never dismiss a trust based on its name alone. If two variants share a party name, the add-on waits for identifying information before saving.
- Settings live under `trustdeck\data\Character_ID.txt`. Back up the data folder before updating. When you save, rename or delete a profile, the previous file is kept with a `.bak` suffix. If the file cannot be read, unload TrustDeck, make a copy of both files, restore a good backup under the original `.txt` name and load it again. Check folder write permissions if saving fails.
- For a first in-game check, save a single available trust, load the add-on again with `/addon reload trustdeck`, then try **Summon** with a free slot. Confirm the trust joins and that another click skips it.

The simulation uses mock Ashita events and 122 trust spells. Live FFXI rendering, keyboard focus, party detection and casting still need in-game testing. Third-party tools and automation may violate Square Enix’s rules and carry account risk.
