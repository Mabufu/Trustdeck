<h1 align="center">
  <img src="docs/logo.svg" width="88" height="88" alt=""><br>
  TrustDeck
</h1>

<p align="center">Save and summon your Final Fantasy XI trust lineups with Windower 4 or Ashita v4.</p>

## Choose your loader

| | Windower 4 | Ashita v4 |
| --- | --- | --- |
| Test build | **[Download Windower ZIP](https://github.com/Mabufu/Trustdeck/raw/refs/heads/main/downloads/TrustDeck-Windower-4-test.zip)** | **[Download Ashita ZIP](https://github.com/Mabufu/Trustdeck/raw/refs/heads/main/downloads/TrustDeck-Ashita-v4-test.zip)** |
| Load in chat | `//lua load TrustDeck` | `/addon load trustdeck` |
| Toggle panel | `//tdk` | `/tdk` |
| Summon | `//tdk summon` | `/tdk summon` |
| Dismiss all | `//tdk unsummon` | `/tdk unsummon` |
| Macro example | `/console tdk summon` | `/tdk summon` |
| Instructions | [Windower guide](TrustDeck/README.md) | [Ashita guide](ashita/trustdeck/README.md) |

Both test builds passed simulations and need in-game testing. Ashita targets the English retail client.

**Published release** · [Windower 4 v1.0.1 ZIP](https://github.com/Mabufu/Trustdeck/raw/refs/tags/v1.0.1/TrustDeck.zip) · [Changelog](CHANGELOG.md) · [Maintainer handoff](HANDOFF.md)

## Quick start

1. Extract the test ZIP into your loader’s `addons` folder. Keep your `data` folder when updating.
2. Run the load command above. Both test builds start hidden, so use the toggle command to open the panel.
3. Choose **From party** or **+ New**, then click **Save profile** and **Summon**.

Switching loaders? [Copy your profiles and theme](ashita/trustdeck/README.md#bring-over-windower-profiles). Each loader saves changes separately.

<p align="center">
  <a href="docs/profiles.png"><img src="docs/profiles.png" width="49%" alt="TrustDeck showing two active trusts and three ready to summon in the Experience profile"></a>
  <a href="docs/editor.png"><img src="docs/editor.png" width="49%" alt="Profile editor with searchable learned trusts and controls to change summon order"></a>
  <br>
  <em>Simulated Windower previews · Click either image to enlarge.</em>
</p>

## Features

- **Save profiles per character.** Copy your current party’s trusts or choose up to five learned trusts.
- **Summon missing trusts** in your chosen order with an adjustable delay between casts.
- **Switch sets** while keeping shared trusts, or dismiss all active trusts in one click.
- **Use chat commands and macros** even with the panel hidden.
- **Customize the panel** with [eight themes](docs/gallery.png) and 70–200% scaling.

---

TrustDeck is an unofficial add-on. Automation may violate Square Enix’s terms and put your account at risk.
