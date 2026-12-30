import { completeConfigBase } from "eslint-config-complete";
import { isaacScriptModConfigBase } from "eslint-config-isaacscript";
import { defineConfig } from "eslint/config";

export default defineConfig(...completeConfigBase, ...isaacScriptModConfigBase);
