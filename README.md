# CrateDeal

[Español](README.es.md)

Addon for WoW Forever (client 1.60, Interface 16001), made by [GG Forge](https://gg-forge.com/en/?ref=cratedeal). In English, Spanish, Portuguese, German, French, Italian and Russian.

Which Waylaid Crate gives Merchant's Favor for the least gold, and buy it in two clicks.

## Usage
- Open the auction house: a small list next to it shows the 5 crates with the cheapest gold per Favor (crate + cheapest fill) for your level.
- **Buy** on a row: a window asks "(1/2) Buy 1x crate for X?" and then "(2/2) Buy 10x fill for Y?". What you already have (bags, bank, and what you bought that is still in the mail) is subtracted. If the price went up, it asks again.
- Crate tooltips show the gold per Favor and the rank.
- Minimap icon (also picked up by MinimapButtonButton and similar): click for the 3 cheapest crates, or to show or hide the list at the auction house. `/cratedeal minimap` hides it.
- **Refresh** scans prices again; the list does nothing while it is updating, and it refreshes by itself after every purchase.
- `/cratedeal` at the auction house: show or hide the list. Elsewhere: the 3 cheapest crates in chat. Also `/cajones` (Spanish) and `/caixas` (Portuguese).

No other addon needed: when you open the auction house, a quick scan of 3 requests gets the lowest price of every crate and fill (if you have [Auctionator](https://www.curseforge.com/wow/addons/auctionator), its prices are used when that scan is old). Then only the crates on the list and their fill are checked live.

## Lightweight
Nothing runs outside the auction house except one tooltip line on crates. No background timers, and 3 requests instead of a full auction house scan.

## Credits
Crate fill lists from [WaylaidFavorTooltip](https://github.com/liamcooper/WaylaidFavorTooltip) (MIT), see `THIRD_PARTY_NOTICES.md`.

## Development
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Releases are published by pushing a `vX.Y.Z` tag (see `docs/publicar.md`).
