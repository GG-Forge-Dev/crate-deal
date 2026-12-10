# Publicar un addon nuevo del catálogo

Lo marcado **(tú)** lo hace Stiven: crear proyectos, iniciar sesión y guardar tokens. El resto lo puede hacer Claude.

## 1. Repositorio
1. Crear el addon desde la plantilla: `scripts/new-addon.ps1 -Name NombreAddon -Slash /comando`.
2. Crear el repo público en la organización: `gh repo create GG-Forge-Dev/nombre-addon --public --source . --push`.
3. Guardar los tokens como secretos del repo **(tú)**:
   - `gh secret set CF_API_TOKEN -R GG-Forge-Dev/nombre-addon`
   - `gh secret set WAGO_API_TOKEN -R GG-Forge-Dev/nombre-addon`

## 2. CurseForge **(tú)**
1. https://authors.curseforge.com → Create Project → World of Warcraft → Addons.
2. Nombre, resumen corto, categoría, licencia MIT, logo (`Media/Logo` en PNG de 400×400).
3. Descripción: la versión de CurseForge de `docs/descripcion.md`.
4. Cuando lo aprueben, copiar el **Project ID** al `.toc`: `## X-Curse-Project-ID: 1234567`.

## 3. Wago **(tú)**
1. https://addons.wago.io → Create addon.
2. Descripción: la versión de Wago de `docs/descripcion.md` (sin enlaces de marca). Website: `https://gg-forge.com/en/?ref=<addon>`.
3. Copiar el ID corto al `.toc`: `## X-Wago-ID: AbCdEf12`.

## 4. Primera versión
1. `## Version:` en el `.toc` y una entrada en `CHANGELOG.md` (en inglés: es lo que ven CurseForge y Wago).
2. `git tag v0.1.0 && git push origin main v0.1.0`.
3. `gh run watch <id> -R GG-Forge-Dev/nombre-addon --exit-status` y comprobar en el log que salen las líneas `Uploading ... Success!` de CurseForge y Wago.

## 5. Después de publicar
- Cuando CurseForge lo apruebe, comprobar que sale en el perfil de autor: https://www.curseforge.com/members/gg_forge/projects (la web de GG Forge no tiene lista de addons).
- Si tienes activado el programa de recompensas de CurseForge, el proyecto nuevo entra solo. Revísalo en la web de autores.
