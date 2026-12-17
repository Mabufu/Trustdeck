# Testing TrustDeck

## Windower 4

The Windower source lives in [TrustDeck](../TrustDeck/). [themes.lua](../TrustDeck/themes.lua) defines the palettes and pixel emblems. Local character settings stay under `TrustDeck/data` and are excluded from version control.

Run the simulation from the repository root with Lua 5.1 or LuaJIT. In a POSIX shell, use a fresh temporary directory for the test profiles.

```sh
test_dir=$(mktemp -d)
mkdir "$test_dir/data"
luajit tests/run.lua "$test_dir"
```

To test with the full Windower spell list, pass the path to a trusted Windower `res/spells.lua` as the second argument. Tests simulate Windower events, party data, UI rendering, profile storage and summon timing. Live game behavior requires an FFXI client.

## Ashita v4

The [Ashita add-on](../ashita/trustdeck/) uses Ashita resources at runtime. The simulation uses a trusted Windower `res/spells.lua` as test data for 122 trusts. From the repository root, set `SPELL_FILE` to the path to that file and run the following in a POSIX shell.

```sh
test_dir=$(mktemp -d)
mkdir -p "$test_dir/addons/trustdeck/data"
cp ashita/trustdeck/*.lua "$test_dir/addons/trustdeck/"
luajit tests/ashita.lua "$test_dir" "$SPELL_FILE"
```

The test simulates Ashita events and ImGui calls. Check rendering, keyboard focus, trust detection and casting in FFXI before releasing.
