# TrustDeck changelog

## Unreleased test builds

Current versions are `1.0.1-toggle2` for Windower and `1.0.1-ashita-test2` for Ashita. Use the debug command to check yours.

- Added [Ashita v4](ashita/trustdeck/README.md) alongside [Windower 4](TrustDeck/README.md). Both use the same character profile format. Ashita uses `/tdk` and Windower uses `//tdk`.
- Both panels start hidden. Use the loader’s toggle command to open or close the panel. Removed the separate `show` and `hide` commands.
- Updated keyboard handling for profile names and trust search. Click outside the panel to return control to the game.
- **The delete command now removes a profile immediately.** Omit the name to delete the selected profile. Both GUI delete buttons still ask for confirmation.
- Fixed the five-trust limit. It now requires Rhapsody in Crimson. Rhapsody in Azure no longer counts.
- Fixed summoning and dismissal stopping with “Party data is loading” when another player was in the zone but out of range.
- Selecting a profile or moving the panel no longer replaces the `.bak` file, so an accidental deletion stays recoverable.
- Commands blocked by an open draft now say so, including when the panel is closed.
- Windower: labels realign after a late text measurement.
- Ashita: the panel and any draft survive zoning. The game no longer receives the mouse release after closing the panel.

## [1.0.1](https://github.com/Mabufu/Trustdeck/releases/tag/v1.0.1) · 2026-12-13

### Chat and macro fix

- Fixed an issue where Windower could ignore `tdk` and `trustdeck` shortcuts. Use `//tdk summon` in chat or `/console tdk summon` in an FFXI macro.
- Profile names with spaces work in quotes, for example `/console tdk summon "Boss fights"`. TrustDeck also filters duplicate command events.
- If you installed 1.0.1 before this fix, download the updated ZIP again. The version number stays the same.

### Dismiss active trusts

- **Dismiss all** beside **Summon** starts immediately, without a confirmation screen. It works even with no saved profiles. **Switch set** still asks before dismissing extra trusts.
- Use `//tdk unsummon` or `//tdk dismiss` with the panel open or hidden. Both commands also accept `all`.
- TrustDeck dismisses verified trusts one at a time, waits for each departure, and stops if the lineup changes unexpectedly. Players and saved profiles stay untouched.
- Use **Stop dismissing** or `//tdk stop` to cancel the remaining steps. A command already sent can still finish.

### Rename profiles

- Click the profile name above the lineup to open the name editor. Type or use the on-screen keyboard, choose **Done**, then **Save profile**.
- Use `//tdk rename Boss fights` to rename the selected profile immediately. While editing, the command changes the draft until you save it.
- The name editor stays open when game chat has focus. Close chat to resume typing or use the on-screen keys.

### Display fixes

- Centered the **Summon** label across themes and GUI scales. TrustDeck rechecks text dimensions after Windower renders the caption.

**Upgrading from 1.0.0** — Keep your existing `TrustDeck/data` folder. Profiles, themes, scale and summon delay carry over.

[Compare 1.0.0 and 1.0.1](https://github.com/Mabufu/Trustdeck/compare/v1.0.0...v1.0.1)

## [1.0.0](https://github.com/Mabufu/Trustdeck/releases/tag/v1.0.0) · 2026-12-13

- Initial public release for Windower 4 with per-character profiles, party capture, ordered summoning and set switching.
- Included eight themes, adjustable panel scale and configurable summon timing.
