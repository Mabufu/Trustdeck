# Testing TrustDeck

The add-on source lives in [TrustDeck](../TrustDeck/). [themes.lua](../TrustDeck/themes.lua) defines the palettes and pixel emblems. Local character settings stay under `TrustDeck/data` and are excluded from version control.

Run the simulation from the repository root with Lua 5.1 or LuaJIT. In a POSIX shell, use a fresh temporary directory for the test profiles.

```sh
test_dir=$(mktemp -d)
mkdir "$test_dir/data"
luajit tests/run.lua "$test_dir"
```

To test with the full Windower spell list, pass the path to a trusted Windower `res/spells.lua` as the second argument. Tests simulate Windower events, party data, UI rendering, profile storage and summon timing. Live game behavior requires an FFXI client.
