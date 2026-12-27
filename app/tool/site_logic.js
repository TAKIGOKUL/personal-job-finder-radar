/* Loads the website's own rules out of docs/app.js, so the app can share them.
   node tool/site_logic.js rules            → lib/site_rules.g.dart (regexes, tabs, company tracker)
   node tool/site_logic.js expect <jobs>    → what the site puts in each tab, for test/parity_test.dart */
"use strict";
const fs = require("fs"), path = require("path"), vm = require("vm");
const src = fs.readFileSync(path.join(__dirname, "../../docs/app.js"), "utf8");
const end = src.indexOf("  /* ---------- radar dial");
if (end < 0) throw new Error("docs/app.js changed shape: radar dial marker not found");

function load(seed) {
  const code = src.slice(0, end) + `
  return { MIN_MONTHLY, TECH, TABS, MNC_GROUPS, MNCS, ST_FILTERS, WALKIN_RE, REGION_RE, INDIA_RE, REMOTE_RE, OPEN_RE, FOREIGN_RE, GERMANY_RE,
    key, markId, tabJobs, allJobs, SORTS, kochiFirst, cityOf };
})()`;
  const window = { JOB_SEED: seed };
  return vm.runInNewContext(code.replace(/^[\s\S]*?\(function \(\) \{/, "(function () {"),
    { window, localStorage: { getItem: () => null, setItem() {} }, document: {}, location: { hash: "" }, URL, console, setTimeout, clearTimeout });
}

const [mode, file] = process.argv.slice(2);
if (mode === "rules") {
  const s = load({ jobs: [] });
  const out = { minMonthly: s.MIN_MONTHLY, tech: s.TECH, tabs: s.TABS, statusFilters: s.ST_FILTERS, companyGroups: s.MNC_GROUPS, re: {},
    companies: s.MNCS.map((m) => ({ name: m.name, re: m.re.source, grp: m.grp, prog: m.prog, st: m.st, stx: m.stx, note: m.note, url: m.url })) };
  for (const k of ["WALKIN_RE", "REGION_RE", "INDIA_RE", "REMOTE_RE", "OPEN_RE", "FOREIGN_RE", "GERMANY_RE"]) out.re[k] = s[k].source;
  const json = JSON.stringify(out, null, 1);
  if (json.includes("'''")) throw new Error("''' in the rules");
  process.stdout.write("// Generated from docs/app.js by tool/site_logic.js. Do not edit.\nconst siteRulesJson = r'''\n" + json + "\n''';\n");
} else if (mode === "expect") {
  const s = load(JSON.parse(fs.readFileSync(file, "utf8")));
  const pool = s.allJobs(), out = { tabs: {}, sorted: {}, ids: [] };
  for (const t of s.TABS) {
    const jobs = s.tabJobs(t.id, pool);
    out.tabs[t.id] = jobs.map(s.key);
    out.sorted[t.id] = Object.fromEntries(Object.entries(s.SORTS).map(([k, f]) => [k, jobs.slice().sort(s.kochiFirst(f)).map(s.key)]));
  }
  out.ids = pool.map((j) => [s.key(j), s.markId(s.key(j))]);
  process.stdout.write(JSON.stringify(out));
}
