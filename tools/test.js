// Prueba el addon fuera del juego: carga los archivos del .toc sobre una
// imitación del API de WoW (tests/wow_mock.lua) y pasa tests/*_test.lua,
// una vez por idioma. Uso: node tools/test.js   (desde la raíz del addon)
"use strict";
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const root = path.resolve(__dirname, "..");
const toc = fs.readdirSync(root).find((f) => f.endsWith(".toc"));
if (!toc) throw new Error("No hay ningún .toc en " + root);
const addon = path.basename(toc, ".toc");
const tocText = fs.readFileSync(path.join(root, toc), "utf8");

// Archivos del addon en el orden del .toc. Las librerías de Libs/ no se cargan:
// el addon tiene que funcionar aunque falten (p. ej. sin icono del minimapa).
const sources = tocText
  .split(/\r?\n/)
  .map((l) => l.trim())
  .filter((l) => l && !l.startsWith("#") && !/^Libs[\\/]/i.test(l))
  .map((l) => l.replace(/\\/g, "/"));
const saved = (tocText.match(/^## SavedVariables(?:PerCharacter)?:\s*(.+)$/gm) || [])
  .flatMap((l) => l.split(":")[1].split(","))
  .map((s) => s.trim())
  .filter(Boolean);
const testDir = path.join(root, "tests");
const tests = fs.readdirSync(testDir).filter((f) => f.endsWith("_test.lua")).sort();

const read = (rel) => fs.readFileSync(path.join(root, rel), "utf8");

function pushString(L, s) {
  lua.lua_pushstring(L, to_luastring(s));
}
function pushFiles(L, list) {
  lua.lua_createtable(L, list.length, 0);
  list.forEach((rel, i) => {
    lua.lua_createtable(L, 0, 2);
    pushString(L, rel);
    lua.lua_setfield(L, -2, to_luastring("path"));
    pushString(L, read(rel));
    lua.lua_setfield(L, -2, to_luastring("code"));
    lua.lua_rawseti(L, -2, i + 1);
  });
}
function setGlobal(L, name, push) {
  push();
  lua.lua_setglobal(L, to_luastring(name));
}

let failures = 0;
for (const locale of ["enUS", "esES", "ptBR", "deDE", "frFR", "itIT", "ruRU"]) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  setGlobal(L, "ADDON_NAME", () => pushString(L, addon));
  setGlobal(L, "WOW_LOCALE", () => pushString(L, locale));
  setGlobal(L, "MOCK", () => pushString(L, read("tests/wow_mock.lua")));
  setGlobal(L, "SOURCES", () => pushFiles(L, sources));
  setGlobal(L, "TESTS", () => pushFiles(L, tests.map((t) => "tests/" + t)));
  setGlobal(L, "SAVED", () => {
    lua.lua_createtable(L, saved.length, 0);
    saved.forEach((s, i) => {
      pushString(L, s);
      lua.lua_rawseti(L, -2, i + 1);
    });
  });
  if (lauxlib.luaL_loadbuffer(L, to_luastring(read("tests/run.lua")), null, to_luastring("@tests/run.lua")) !== 0) {
    throw new Error(lua.lua_tojsstring(L, -1));
  }
  if (lua.lua_pcall(L, 0, 1, 0) !== 0) {
    console.log(`[${locale}] ERROR: ${lua.lua_tojsstring(L, -1)}`);
    failures++;
    continue;
  }
  failures += lua.lua_tointeger(L, -1);
}
if (failures > 0) {
  console.log(`${failures} fallo(s).`);
  process.exit(1);
}
console.log("Todo bien.");
