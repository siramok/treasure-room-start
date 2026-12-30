// Loading isaacscript-common initializes Repentance-only engine bindings. Use the same feature
// check as isRepentance() and load only the applicable entry point.
import type * as Afterbirth from "./afterbirth";
import type * as Repentance from "./main";

declare function require(this: void, path: "./main"): typeof Repentance;
declare function require(this: void, path: "./afterbirth"): typeof Afterbirth;

const spriteMeta = getmetatable(Sprite) as LuaMap<string, unknown> | undefined;
const spriteClass = spriteMeta?.get("__class") as
  LuaMap<string, unknown> | undefined;
if (typeof spriteClass?.get("GetAnimation") === "function") {
  require("./main").main();
} else {
  require("./afterbirth").initAfterbirth();
}
