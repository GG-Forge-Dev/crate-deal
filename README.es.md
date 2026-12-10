# CrateDeal

[English](README.md)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=cratedeal). En inglés, español, portugués, alemán, francés, italiano y ruso.

Qué Cajón arrebatado da el Favor de mercader más barato, y comprarlo con dos clics.

## Uso
- Abre la subasta: al lado sale una lista pequeña con los 5 cajones de tu nivel que menos oro cuestan por punto de Favor (cajón + relleno más barato).
- **Comprar** en una fila: una ventana pregunta «(1/2) ¿Comprar 1x cajón por X?» y luego «(2/2) ¿Comprar 10x relleno por Y?». Descuenta lo que ya tienes (bolsas, banco y lo comprado que sigue en el correo). Si el precio ha subido, vuelve a preguntar.
- El tooltip de cada cajón dice su coste por Favor y su puesto.
- Icono del minimapa (también lo recogen MinimapButtonButton y parecidos): clic para los 3 cajones más baratos, o para mostrar u ocultar la lista en la subasta. `/cajones minimap` lo oculta.
- **Actualizar** vuelve a buscar los precios; la lista no deja hacer nada mientras actualiza, y se actualiza sola después de cada compra.
- `/cajones` en la subasta: muestra u oculta la lista. En otro sitio: los 3 cajones más baratos en el chat. También `/cratedeal`.

No necesita otro addon: al abrir la subasta, un escaneo rápido de 3 consultas saca el precio mínimo de cada cajón y relleno (si tienes [Auctionator](https://www.curseforge.com/wow/addons/auctionator), se usan sus precios cuando ese escaneo es viejo). Después solo se comprueban en vivo los cajones de la lista y su relleno.

## Ligero
Fuera de la subasta no hace nada salvo una línea en el tooltip de los cajones. Sin temporizadores en segundo plano, y 3 consultas en vez de escanear la subasta entera.

## Créditos
Listas de relleno de [WaylaidFavorTooltip](https://github.com/liamcooper/WaylaidFavorTooltip) (MIT), ver `THIRD_PARTY_NOTICES.md`.
