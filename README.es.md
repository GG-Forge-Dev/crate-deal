# CrateDeal

[English](README.md)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=cratedeal). En inglés, español y portugués.

Qué Cajón arrebatado da el Favor de mercader más barato, y comprarlo con dos clics.

## Uso
- Abre la subasta: al lado sale una lista pequeña con los 5 cajones de tu nivel que menos oro cuestan por punto de Favor (cajón + relleno más barato).
- Primer clic en una fila: compra el cajón. Segundo clic: el relleno que te falta (descuenta lo que ya llevas). Si el precio ha subido desde que se comprobó, pide otro clic.
- El tooltip de cada cajón dice su coste por Favor y su puesto.
- `/cajones` en la subasta: muestra u oculta la lista. En otro sitio: los 3 cajones más baratos en el chat. También `/cratedeal`.

Los precios salen de tu último escaneo de [Auctionator](https://www.curseforge.com/wow/addons/auctionator); en la subasta solo se comprueban en vivo los cajones de la lista y su relleno.

## Ligero
Fuera de la subasta no hace nada salvo una línea en el tooltip de los cajones. Sin temporizadores en segundo plano ni escaneos completos de la subasta.

## Créditos
Listas de relleno de [WaylaidFavorTooltip](https://github.com/liamcooper/WaylaidFavorTooltip) (MIT), ver `THIRD_PARTY_NOTICES.md`.
