# Addon del catálogo de GG Forge

Addon para **WoW Forever** (cliente 1.60, `## Interface: 16001`, `## AllowLoadGameType: camelot`). Sale de la plantilla de addons de GG Forge.

## Filosofía (no negociable)
- **Exageradamente ligero.** Sin `OnUpdate` ni temporizadores repetitivos salvo que no haya otra forma. La ventana se crea al abrirla por primera vez. Los eventos se registran después de `ADDON_LOADED` y solo los imprescindibles. Las listas tienen tope.
- **Poco invasivo.** Nada aparece en pantalla sin motivo. Nada en mazmorras, bandas o combate si no hace falta. Ventanas pequeñas, movibles y que se cierran con Escape.
- **Fácil de entender.** Una cosa bien hecha. Comandos cortos, ayuda con `/comando help`.
- **Tres idiomas:** inglés, español y portugués (`Locales.lua`). Los tests comprueban que no falte ningún texto ni hueco `%s`.

## Límites del cliente
- **Valores secretos:** en combate y en algunas instancias el cliente devuelve valores que no se pueden comparar ni usar como clave. Todo lo que venga de unidades, GUID, chat o botín pasa por `ns.Secret(v)` antes de usarse.
- **El registro de combate no está disponible** (es una función protegida en este cliente).
- **Nada automático que necesite un clic:** escribir en canales públicos, comprar, usar objetos, etc. requieren una pulsación del jugador. El addon prepara, el jugador pulsa.
- Los nombres del chat llegan con el reino ("Nombre-Reino"): compara por GUID o normaliza con `Ambiguate`.
- Nunca automatizar el juego (bots) ni nada contra la política de addons de Blizzard.

## Marca GG Forge (en todos los addons)
- `Brand.lua`: `Brand.AddLogo(frame)` (logo tenue de fondo), `Brand.AddCredit(frame)` ("Desarrollado por GG Forge" + web para copiar con `?ref=<addon>`) y `Brand.TooltipLine(tip)`.
- Paneles junto a una ventana del juego (la subasta): `Brand.SidePanel(frame)` al crearlo y, al abrir esa ventana, enseñarlo solo si `not Brand.OtherSidePanelShown(frame)`. Así de los addons de GG Forge solo se ve un panel a la vez y cada pestaña lateral cambia al suyo.
- `.toc`: `## Author: GG Forge` y `## X-Website: https://gg-forge.com`.
- Descripciones en `docs/descripcion.md`: en CurseForge, la web con `?ref=<addon>` al final; en Wago, solo el crédito de autor (su contrato prohíbe promocionar marcas) y la web en el campo Website.
- La marca nunca tapa nada ni aparece sola en pantalla: va dentro de la ventana del addon o en su tooltip.

## Pruebas
```
cd tools && npm ci && cd ..
node tools/check.js   # sintaxis Lua 5.1 y archivos del .toc
node tools/test.js    # carga el addon sobre tests/wow_mock.lua y pasa tests/*_test.lua
```
Las comprobaciones comunes (variables globales, SavedVariables, textos de los tres idiomas) van en `tests/run.lua`; los tests propios del addon, en `tests/*_test.lua`. Si el addon usa una función del juego que el mock no tiene, añádela a `tests/wow_mock.lua`.

## Publicar
Pasos en `docs/publicar.md`. Resumen: tag `vX.Y.Z` y el workflow `Release` comprueba, prueba, quita comentarios y sube el zip a GitHub, CurseForge y Wago.
