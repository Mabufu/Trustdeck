<h1 align="center">
  <img src="docs/logo.svg" width="104" height="104" alt=""><br>
  TrustDeck
</h1>

A Windower 4 add-on for Final Fantasy XI. Save the trusts in your current party, build ordered profiles from learned spells, and summon missing members with a click.

**[Download TrustDeck 1.0.1](https://github.com/Mabufu/Trustdeck/raw/refs/tags/v1.0.1/TrustDeck.zip)** · [Release notes](https://github.com/Mabufu/Trustdeck/releases/tag/v1.0.1) · [Changelog](CHANGELOG.md) · [User guide](TrustDeck/README.md) · [Preview all eight themes](docs/gallery.png)

## Quick start

1. Extract **TrustDeck.zip** into Windower’s `addons` directory. The entry point should be `addons/TrustDeck/TrustDeck.lua`. When updating, unload the add-on first and keep the existing `TrustDeck/data` folder.
2. In FFXI, type `//lua load TrustDeck`. Use `//tdk` to toggle the panel.
3. Choose **From party** to copy your trusts or **+ New** to build a lineup. Click **Save profile**.
4. Click **Summon** to fill missing slots. **Switch set** asks before dismissing extra trusts. **Dismiss all** starts dismissing all active trusts immediately, without a confirmation screen.

From chat, use `//tdk summon` for the selected profile or `//tdk unsummon` to start dismissing all active trusts immediately. Both work with the panel hidden. Use `//tdk stop` to cancel the remaining steps.

## Chat and macros

The [1.0.2-dev ZIP](https://github.com/Mabufu/Trustdeck/raw/refs/heads/main/TrustDeck.zip) includes a fallback for Windower command shortcuts. After updating, type `//lua reload TrustDeck` and check the loaded version with `//lua c TrustDeck debug`.

| Action | In-game chat | FFXI macro line |
| --- | --- | --- |
| Summon the selected profile | `//tdk summon` | `/console tdk summon` |
| Summon a named profile | `//tdk summon "Boss fights"` | `/console tdk summon "Boss fights"` |
| Dismiss all trusts | `//tdk unsummon` | `/console tdk unsummon` |
| Stop the queue | `//tdk stop` | `/console tdk stop` |

If the shortcut fails, send the command directly with `//lua c TrustDeck summon` in chat or `/console lua c TrustDeck summon` in a macro. Both direct forms also work with 1.0.1.

## Rename a profile

Click the profile name above the trust list. Type a new name or use the on-screen keys, then choose **Done** and **Save profile**. You can also rename the selected profile directly from the main panel with `//tdk rename Boss fights`.

![TrustDeck profile name editor with clickable keys](docs/keyboard.png)

## Themes

Open **Themes** beside **Profiles** to preview a palette, then click **Apply theme**. Each character can have a different theme. Try `//tdk theme windurst` or use `//tdk theme reset` to restore Original and its crystal card emblem.

![Simulated TrustDeck theme picker with Crystal Blue selected](docs/themes.png)

The preview uses simulated party data and Windower drawing calls. Font rendering can vary in the game.

## Development

The add-on source lives in [TrustDeck](TrustDeck/). [themes.lua](TrustDeck/themes.lua) defines the palettes and pixel emblems. Local character settings stay under `TrustDeck/data` and are excluded from version control.

Run the simulation from the repository root with Lua 5.1 or LuaJIT. In a POSIX shell, use a fresh temporary directory for the test profiles.

```sh
test_dir=$(mktemp -d)
mkdir "$test_dir/data"
luajit tests/run.lua "$test_dir"
```

To test with the full Windower spell list, pass the path to a trusted Windower `res/spells.lua` as the second argument. Tests simulate Windower events, party data, UI rendering, profile storage and summon timing. Live game behavior requires an FFXI client.

TrustDeck is an unofficial third-party add-on For Windower 4. Automation may violate Square Enix’s terms and carry account risk.
