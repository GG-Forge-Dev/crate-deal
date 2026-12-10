// Revisa los .lua del addon con la gramática de Lua 5.1 (la del juego): un
// error de sintaxis o algo de Lua 5.3 (// o goto) se ve aquí y no en el juego.
// También avisa si el .toc lista un archivo que no existe o si hay un .lua que
// el .toc no carga. Uso: node tools/check.js   (desde la raíz del addon)
"use strict";
const fs = require("fs");
const path = require("path");
const luaparse = require("luaparse");

const root = path.resolve(__dirname, "..");
const toc = fs.readdirSync(root).find((f) => f.endsWith(".toc"));
const listed = fs
  .readFileSync(path.join(root, toc), "utf8")
  .split(/\r?\n/)
  .map((l) => l.trim())
  .filter((l) => l && !l.startsWith("#"))
  .map((l) => l.replace(/\\/g, "/"));

let errors = 0;
for (const rel of listed) {
  if (!fs.existsSync(path.join(root, rel))) {
    console.log(`${toc}: lista ${rel}, que no existe`);
    errors++;
  }
}
const own = fs.readdirSync(root).filter((f) => f.endsWith(".lua"));
for (const f of own) {
  if (!listed.includes(f)) {
    console.log(`${f}: el .toc no lo carga`);
    errors++;
  }
  try {
    luaparse.parse(fs.readFileSync(path.join(root, f), "utf8"), { luaVersion: "5.1" });
  } catch (e) {
    console.log(`${f}: ${e.message}`);
    errors++;
  }
}
if (errors > 0) process.exit(1);
console.log(`${own.length} archivos Lua correctos.`);
