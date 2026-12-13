# TrustDeck changelog

## Unreleased

- Made `tdk` the primary command and added fallback handling for `tdk` and `trustdeck` when Windower passes through an unhandled console command or the original chat or macro line.
- Added tests for quoted profile names, direct add-on commands and duplicate command events.

## [1.0.1](https://github.com/Mabufu/Trustdeck/releases/tag/v1.0.1) · 2026-12-13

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
