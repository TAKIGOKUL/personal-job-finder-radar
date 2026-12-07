// Run: node --test tests/referrals.test.js
// The posts below are made up. Never commit real posts from a private group.
const test = require("node:test");
const assert = require("node:assert");
const { parse } = require("../docs/referrals.js");

const PASTE = `🚨 Referral Alert 🚨

Company - Example Labs
Role - Backend Developer Intern
Batch - 2026/2027
Stipend - 30,000 - 35,000/month
Location - Bengaluru

Requirements:
• Python and SQL

How to Apply:
https://forms.example.com/abc?ref=x1
Example Forms
Preview text that repeats the post
🚨 Referral Alert 🚨

Company - Sample Corp
Role - Product Analyst
Batch - 2022/2025
CTC - 12-25 LPA
Location - Pune

• 1–3 years in an analytics role.

How to Apply:
Email jobs@sample.example with the subject "Product Analyst": attach your CV.
🚨 Referral Alert 🚨

Company - Demo Soft
Role - QA Intern
Batch - 2026
Location - Remote

• 6 months – 1 year of experience in testing.

How to Apply:
Send your CV to: hr@demo.example`;

test("reads every post in a paste", () => {
  const [a, b, c] = parse(PASTE, "2026-12-03");
  assert.deepStrictEqual([a.company, a.title, a.location, a.category, a.job_type], ["Example Labs", "Backend Developer Intern", "Bengaluru", "Software Dev", "Internship"]);
  assert.strictEqual(a.salary_min_monthly_inr, 30000);
  assert.strictEqual(a.apply_url, "https://forms.example.com/abc?ref=x1"); // referral codes must survive
  assert.ok(a.details.includes("Python and SQL") && !a.details.includes("Preview text"));
  assert.strictEqual(a.needs_exp, false);

  assert.strictEqual(b.salary_min_monthly_inr, 100000);
  assert.deepStrictEqual([b.apply_email, b.apply_subject, b.needs_exp], ["jobs@sample.example", "Product Analyst", true]);

  assert.ok(b.details.endsWith("attach your CV.")); // the next post's heading must not stick to it
  assert.strictEqual(b.salary_text, "₹12-25 LPA");

  assert.deepStrictEqual([c.apply_email, c.salary_min_monthly_inr, c.needs_exp], ["hr@demo.example", null, false]);
});

test("reads a Telegram Desktop export, with its dates", () => {
  const json = JSON.stringify({ messages: [
    { date: "2026-11-30T10:00:00", text: ["Company - Example Labs\nRole - AI Intern\nHow to Apply:\n", { type: "link", text: "https://example.com/a" }] },
    { date: "2026-11-30T11:00:00", text: "Good morning all" },
  ] });
  const out = parse(json, "2026-12-03");
  assert.strictEqual(out.length, 1);
  assert.deepStrictEqual([out[0].first_seen, out[0].apply_url, out[0].category], ["2026-11-30", "https://example.com/a", "AI/ML"]);
});

test("reads deadlines like the scraper does", () => {
  const { toDate } = require("../docs/referrals.js");
  for (const [text, want] of [["10th December 2026", "2026-12-10"], ["10 Dec", "2026-12-10"], ["Dec 10th", "2026-12-10"], ["10/12/2026", "2026-12-10"],
    ["5 Jan", "2027-01-05"], ["12th Dec, 10 AM", "2026-12-12"], ["10-Dec-26", "2026-12-10"], ["2 Dec", "2026-12-02"], ["31 Feb", null], ["ASAP", null]]) assert.strictEqual(toDate(text, "2026-12-07"), want, text);
  const [p] = parse("Company - Example Labs\nRole - QA Intern\nLast Date: 15th Dec\nHow to Apply:\nhttps://x.example", "2026-12-07");
  assert.strictEqual(p.deadline, "2026-12-15");
  assert.strictEqual(parse(PASTE, "2026-12-07")[0].deadline, null);
});

test("ignores text with no posts", () => assert.deepStrictEqual(parse("hello", "2026-12-03"), []));
