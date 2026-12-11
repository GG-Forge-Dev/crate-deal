# CrateDeal

[English](README.md)

![CrateDeal junto a la subasta](docs/screenshot.png)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=cratedeal). En inglés, español, portugués, alemán, francés, italiano y ruso.

Qué Cajón arrebatado da el Favor de mercader más barato, y comprarlo con dos clics.

## Uso
- Abre la subasta: al lado sale una lista pequeña con los 5 cajones de tu nivel que menos oro cuestan por punto de Favor (cajón + relleno más barato).
- **Comprar** en una fila: una ventana pregunta «(1/2) ¿Comprar 1x cajón por X?» y luego «(2/2) ¿Comprar 10x relleno por Y?». Descuenta lo que ya tienes (bolsas, banco y lo comprado que sigue en el correo). Si el precio ha subido, vuelve a preguntar.
- Icono del minimapa (también lo recogen MinimapButtonButton y parecidos): clic en la subasta para mostrar u ocultar la lista. `/cajones minimap` lo oculta.
- **Actualizar** vuelve a buscar los precios; la lista no deja hacer nada mientras actualiza, y se actualiza sola después de cada compra.
- Una pestaña en el borde de la subasta (una caja con la marca de GG Forge) también muestra u oculta la lista.
- `/cajones` en la subasta: muestra u oculta la lista. También `/cratedeal`.

Solo precios reales y solo en la subasta: al abrirla, un escaneo rápido de 3 consultas saca el precio mínimo de cada cajón y relleno, y después se comprueba el precio exacto de lo que enseña la lista. Los precios cambian mucho, así que al cerrarla no se guarda nada. No necesita otro addon.

## Ligero
Fuera de la subasta no hace nada. Sin temporizadores en segundo plano, y 3 consultas en vez de escanear la subasta entera.

## Créditos
Listas de relleno de [WaylaidFavorTooltip](https://github.com/liamcooper/WaylaidFavorTooltip) (MIT), ver `THIRD_PARTY_NOTICES.md`.
