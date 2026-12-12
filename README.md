# CrateDeal

[Español](README.es.md)

![CrateDeal next to the auction house](docs/screenshot.png)

Addon for WoW Forever (client 1.60, Interface 16001), made by [GG Forge](https://gg-forge.com/en/?ref=cratedeal). In English, Spanish, Portuguese, German, French, Italian and Russian.

Which Waylaid Crate gives Merchant's Favor for the least gold, and buy it in two clicks.

## Usage
- Open the auction house: a small list next to it shows the 5 crates with the cheapest gold per Favor (crate + cheapest fill) for your level.
- **Buy** on a row: a window asks "(1/2) Buy 1x crate for X?" and then "(2/2) Buy 10x fill for Y?". What you already have (bags, bank, and what you bought that is still in the mail) is subtracted. If the price went up, it asks again.
- Minimap icon (also picked up by MinimapButtonButton and similar): click at the auction house to show or hide the list. `/cratedeal minimap` hides it.
- **Refresh** scans prices again; the list does nothing while it is updating, and it refreshes by itself after every purchase.
- A side tab on the auction house (a crate with the GG Forge mark) also shows or hides the list.
- `/cratedeal` at the auction house: show or hide the list. Also `/cajones` (Spanish), `/caixas` (Portuguese), `/kisten` (German), `/caisses` (French) and `/casse` (Italian).

Only real prices, only at the auction house: when you open it, a quick scan of 3 requests gets the lowest price of every crate and fill, and then the exact price of what the list shows is checked. Prices change a lot, so nothing is kept after you close it. No other addon needed.

## Lightweight
Nothing runs outside the auction house. No background timers, and 3 requests instead of a full auction house scan.

## Credits
Crate fill lists from [WaylaidFavorTooltip](https://github.com/liamcooper/WaylaidFavorTooltip) (MIT), see `THIRD_PARTY_NOTICES.md`.

## Development
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Releases are published to CurseForge and Wago by pushing a `vX.Y.Z` tag (see `docs/publicar.md`).
