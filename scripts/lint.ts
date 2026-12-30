import { execSync } from "node:child_process";

// Use the project's pinned tools. Linting should never install global packages.
const checks = [
  "tsc --noEmit",
  "tsc --project scripts/tsconfig.json",
  "eslint --max-warnings 0 .",
  "prettier --check .",
  "ts-prune --error",
  "cspell --no-progress --no-summary .",
  "cspell-check-unused-words",
];

for (const check of checks) {
  try {
    execSync(check, { stdio: "inherit" });
  } catch {
    process.exitCode = 1;
  }
}
