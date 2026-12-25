# TrustDeck maintainer handoff

**Next step — test both ZIPs in Final Fantasy XI.** Start with keyboard focus on Windower and party detection on Ashita. Record results separately for each loader. The [published v1.0.1 release](https://github.com/Mabufu/Trustdeck/releases/tag/v1.0.1) covers Windower only.

## What’s running

This handoff covers the test builds listed below, including the fixes in [pull request #1](https://github.com/Mabufu/Trustdeck/pull/1). Those fixes passed simulation only. Use the [download table](README.md#choose-your-loader) for the current test builds. The root `TrustDeck.zip` is the older Windower package.

| | [Windower 4](TrustDeck/README.md) | [Ashita v4](ashita/trustdeck/README.md) |
| --- | --- | --- |
| Debug version | `1.0.1-toggle2` | `1.0.1-ashita-test2` |
| Entry point | [TrustDeck.lua](TrustDeck/TrustDeck.lua) | [trustdeck.lua](ashita/trustdeck/trustdeck.lua) |
| Load | `//lua load TrustDeck` | `/addon load trustdeck` |
| Toggle, diagnose | `//tdk`, `//tdk debug` | `/tdk`, `/tdk debug` |
| Macro | `/console tdk summon` | `/tdk summon` |

Both test builds start hidden. The bare command toggles the panel. Separate `show` and `hide` commands were removed. Ashita targets the English retail client. The [changelog](CHANGELOG.md) separates these changes from published behavior.

## First in-game checks

Back up each loader’s `data` folder. Use disposable profiles and stand idle in a trust-enabled area. For each failure, capture the loader version, debug output, action, expected result and actual result. Include a screenshot for visual issues and redact unrelated chat.

1. **Load and toggle.** Log in, reload, and try a macro with the panel closed. Expect no startup panel and one action per invocation. Windower can deliver one command through multiple events.
2. **Check typing.** Click a profile name and type `WASD`. Previously these keys moved the character while the on-screen keys worked. Verify that only the name changes. Test Enter, Esc, clicking outside, switching windows and unloading while focused. Confirm game controls return. Repeat in trust search. On Windower, see [input blocking issue #788](https://github.com/Windower/Issues/issues/788).
3. **Check party identity before dismissing.** Manually summon a trust and compare the debug output, visible names and **From party** order. Try Shantotto and Shantotto II separately. Include another player if possible, both nearby and far away in the same zone. A distant player must not block summoning. Stop if a player appears as a trust. On Ashita, inspect the slot ID, spawn flags, owner and model lookup in [tdk_game.lua](ashita/trustdeck/tdk_game.lua) if detection differs.
4. **Exercise the queue.** Start with a single missing trust. Summon twice and verify the second call skips it. Try a longer lineup, stop mid-queue and zone during a separate run. Check that five trusts are allowed only with Rhapsody in Crimson. **Switch set** asks before dismissing extras. **Dismiss all** and `unsummon` start immediately. Use them only when ready to release all active trusts.
5. **Check persistence.** Save, reorder, rename and reload. Test the GUI delete confirmation and Cancel. The text command deletes immediately, so use an explicit disposable name. Omitting the name deletes the selected profile. Verify unrelated profiles and party members stay intact. Zone with a draft open and check that the panel and draft remain. On Ashita, also log out for over 60 seconds and check that the panel starts hidden.
6. **Check layout.** Inspect the summon label, trust names, right-aligned header and “In party” labels, dragging and click targets at 70%, 100% and a larger scale. Check a light and a dark theme. The README images are simulated Windower previews.

## Where to change behavior

The loaders have separate Lua implementations. A fix in one directory does not propagate to the other. Compare corresponding modules when changing common behavior.

| Concern | Windower under `TrustDeck/` | Ashita under `ashita/trustdeck/` |
| --- | --- | --- |
| Events, commands, login, queue polling | `TrustDeck.lua` | `trustdeck.lua` |
| Party, learned spells, recasts, identity | `roster.lua` | `tdk_game.lua`, `tdk_roster.lua` |
| Summon and dismissal queue | `summon.lua` | `tdk_summon.lua` |
| Editing, keyboard focus, confirmations | `interface.lua` | `tdk_interface.lua` |
| Drawing and mouse input | `panel.lua` uses text and primitives | `tdk_panel.lua` uses ImGui |
| Storage and palettes | `profiles.lua`, `themes.lua` | `tdk_profiles.lua`, `tdk_themes.lua` |

- **Party safety.** A name alone cannot authorize dismissal. Recheck the live party after each action. If the expected change never arrives, the queue times out after 12 seconds.
- **Cast timing.** The next cast waits for both the configured interval since the previous cast and three seconds since the trust joined. The interval defaults to seven seconds and supports 6–30. Preserve recovery timing across stop and restart.
- **Zoning on Ashita.** Player data disappears while zoning, so the panel is suspended and the queue stops. An absence of 60 seconds counts as a logout.
- **Profiles.** The character’s `.txt` stores ordered spell IDs and settings. The `.theme` file stores the palette. Preserve legacy headers and the `.bak` recovery path. An existing backup changes only when the saved lineups or names change, not on selection or panel moves. Both loaders can [use a copy of the same files](ashita/trustdeck/README.md#bring-over-windower-profiles). They save independently.

## Verify and package

Follow the [simulation instructions](tests/README.md) from the repository root. Use a fresh temporary directory for each run. The Windower suite passed under Lua 5.1 and LuaJIT. The Ashita suite passed under LuaJIT with mocked Ashita and ImGui APIs. Both exercised 122 trusts. Ashita uses the Windower spell table only as test data.

The ZIPs in `downloads/` are checked-in files. After changing code or a bundled guide, rebuild the affected archive. From the repository root, this Python 3 snippet recreates both from the install files, excluding character data.

```sh
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

for root, loader in [(Path("TrustDeck"), "Windower-4"), (Path("ashita/trustdeck"), "Ashita-v4")]:
    target = Path("downloads") / f"TrustDeck-{loader}-test.zip"
    files = sorted(root.glob("*.lua")) + [root / "README.md"]
    if loader == "Windower-4":
        files.append(root / "solid.bmp")
    with ZipFile(target, "w", ZIP_DEFLATED, compresslevel=9) as archive:
        for file in files:
            archive.write(file, file.relative_to(root.parent))
    with ZipFile(target) as archive:
        assert archive.testzip() is None
        print(target, archive.namelist())
PY
```

Extract each ZIP into a clean `addons` directory. Check that the entry point is exactly one folder deep, then run the in-game checks above. Before publishing, align the version strings, bundled guides, changelog, tags and download links. Keep test builds distinct from the published release.
