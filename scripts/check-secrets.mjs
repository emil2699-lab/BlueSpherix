import { execFileSync } from "node:child_process";
import { readFileSync, statSync } from "node:fs";
import { extname, relative, resolve } from "node:path";

const root = resolve(import.meta.dirname, "..");
const textExtensions = new Set([
  "", ".css", ".html", ".js", ".json", ".jsx", ".md", ".mjs", ".plist", ".sh", ".swift", ".ts", ".tsx", ".txt", ".xml", ".yml", ".yaml",
]);
const ignored = /^(?:node_modules|\.git|\.next|graphify-out|dist)\//;
const files = execFileSync("git", ["ls-files", "-co", "--exclude-standard"], { cwd: root, encoding: "utf8" })
  .split("\n").filter(Boolean).filter(file => !ignored.test(file));

const checks = [
  ["chiave privata", /-----BEGIN (?:OPENSSH |RSA |EC |DSA )?PRIVATE KEY-----/],
  ["token GitHub", /\b(?:ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,})\b/],
  ["chiave OpenAI", /\bsk-(?:proj-)?[A-Za-z0-9_-]{24,}\b/],
  ["chiave AWS", /\bAKIA[0-9A-Z]{16}\b/],
  ["segreto assegnato", /\b(?:MYFXBOOK|NOTION|API|AUTH|ACCESS|SECRET)[A-Z0-9_]*(?:KEY|TOKEN|PASSWORD|SECRET)\s*[:=]\s*["'][^"'${}\s][^"'${}]{7,}["']/i],
  ["password letterale", /["'](?:password|passwd|pwd)["']\s*:\s*["'](?!example|placeholder|password)[^"'${}\s][^"'${}]{7,}["']/i],
];

const findings = [];
for (const file of files) {
  const absolute = resolve(root, file);
  if (!textExtensions.has(extname(file).toLowerCase()) || statSync(absolute).size > 5_000_000) continue;
  const content = readFileSync(absolute, "utf8");
  for (const [label, pattern] of checks) {
    const match = pattern.exec(content);
    if (!match) continue;
    const line = content.slice(0, match.index).split("\n").length;
    findings.push(`${relative(root, absolute)}:${line} (${label})`);
  }
}

if (findings.length) {
  console.error("Controllo segreti fallito:\n" + findings.map(item => `- ${item}`).join("\n"));
  process.exit(1);
}
console.log(`Controllo segreti completato: ${files.length} file esaminati.`);
