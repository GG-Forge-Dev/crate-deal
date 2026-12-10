# Plantillas de descripción

Hay dos, porque las normas no son iguales:
- **CurseForge** permite la web del autor y enlaces de donación **al final** de la descripción, en tamaño moderado (Moderation Policies, oct. 2026).
- **Wago** prohíbe "any form of advertising or promotion to a brand or service" en el addon y en su página (Developer Agreement, cláusula 1(c)(7)). Allí va solo el crédito de autor, sin enlace ni llamada a visitar la web; la web va en el campo **Website** de la ficha, que es un campo propio de Wago. Si Wago confirma por escrito que se permite más, se cambia.

Sustituye el texto entre corchetes. Va en inglés (es el idioma que más se lee en las dos webs); la línea de idiomas avisa de que el addon está en español y portugués.

## CurseForge

---

A free addon for **World of Warcraft Forever**, made by [GG Forge](https://gg-forge.com/en/?ref=cratedeal).

Which **Waylaid Crate** gives **Merchant's Favor** for the least gold, and buy it in two clicks at the auction house.

## How it works

1. Open the auction house: a small list next to it shows the 5 crates with the cheapest gold per Favor for your level (crate + cheapest fill).
2. Click **Buy** on a row: it asks "(1/2) Buy 1x crate?" and then "(2/2) Buy 10x fill?". What you already have, even in the mail, is subtracted; if the price went up, it asks again.
3. Crate tooltips show the gold per Favor and the rank, anywhere.

No other addon needed: opening the auction house runs a quick 3-request scan (Auctionator prices are used too if you have it). Only the listed crates and their fill are then checked live.

## Commands

- `/cratedeal` at the auction house: show or hide the list. Elsewhere: the 3 cheapest crates in chat.

## Lightweight

Nothing runs outside the auction house except one tooltip line on crates. No background timers, and 3 requests instead of a full auction house scan. English, Spanish and Portuguese.

## More from GG Forge

More free addons for WoW Forever and other projects at **[gg-forge.com](https://gg-forge.com/en/?ref=cratedeal)**.

Source code: https://github.com/GG-Forge-Dev/crate-deal

---

## Wago

---

A free addon for **World of Warcraft Forever**, by GG Forge.

[Mismo texto que en CurseForge desde "Una o dos frases" hasta "Lightweight", incluido.]

Source code: https://github.com/GG-Forge-Dev/crate-deal

---

Campo **Website** de la ficha: `https://gg-forge.com/en/?ref=cratedeal`
