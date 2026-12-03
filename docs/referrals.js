/* Reads job-referral posts ("Company - … / Role - … / How to Apply: …") pasted from a private group,
   or a Telegram Desktop JSON export. Runs only in the browser: posts are never uploaded or committed. */
(function (root) {
  "use strict";

  // Same fields as scraper/radar.py, matched on the role name only.
  const CATS = [
    ["AI/ML", /\b(ai|ml|machine learning|deep learning|gen ?ai|generative|llm|nlp|computer vision|data scien\w*|artificial intelligence|mlops|prompt|agentic)\b/i],
    ["Data", /\b(data (engineer|analyst|analytics|engineering)|analytics|business intelligence|bi|power bi|sql|etl|big data)\b/i],
    ["DevOps/Cloud", /\b(devops|cloud|sre|site reliability|aws|azure|gcp|kubernetes|platform engineer|infrastructure|system(s)? (admin\w*|engineer)|network engineer|cyber ?security|security|technical support|it support|support engineer)\b/i],
    ["Mobile", /\b(android|ios|flutter|react native|mobile|kotlin|swift)\b/i],
    ["Web Dev", /\b(web|front[ -]?end|full[ -]?stack|react|angular|vue|node|php|laravel|mern|mean|django|wordpress|javascript|typescript|next\.?js)\b/i],
    ["Software Dev", /\b(software|developer|development engineer|programmer|sde|swe|back[ -]?end|engineer|java|python|\.net|golang|rust|qa|quality assurance|test(er|ing)?|automation|embedded|firmware|technical)\b/i],
  ];
  const NON_TECH = /\b(marketing|sales|recruit\w*|selection specialist|hr|human resources|finance|founder\S* office|project\/program|program manager|project manager|product (intern|growth|manag\w*)|business (analyst|develop\w*)|content writer)\b/i;
  const categoryOf = (role) => NON_TECH.test(role) ? "Other" : (CATS.find(([, re]) => re.test(role)) || ["Other"])[0];

  function pay(text) {
    if (!text) return null;
    const m = /(\d[\d,]*(?:\.\d+)?)\s*(k|l|lpa|lakhs?)?/i.exec(text);
    if (!m) return null;
    let v = parseFloat(m[1].replace(/,/g, ""));
    if (/lpa|lakh|\bl\b/i.test(text)) return Math.round(v * 1e5 / 12);
    if (/\d\s*k\b/i.test(text)) v *= 1000;
    return /year|annum|p\.?a\b/i.test(text) ? Math.round(v / 12) : Math.round(v);
  }

  /* True when the post asks for a year or more of experience, or is only for batches of 2024 and earlier. */
  function wantsExperience(text, batch) {
    if (/\bfreshers?\b/i.test(text)) return false;
    const years = [...text.matchAll(/(\d+(?:\.\d+)?)\s*(?:[-–]|to)?\s*(?:\d+(?:\.\d+)?)?\s*\+?\s*(?:years?|yrs?)\b/gi)]
      .filter((m) => !/(months?|mos?)\s*(?:[-–]|to)\s*$/i.test(text.slice(0, m.index))); // "6 months – 1 year"
    if (years.some((m) => parseFloat(m[1]) >= 1 && /experience|background|\bin\b/i.test(text.slice(m.index, m.index + 90)))) return true;
    const y = (batch.match(/20\d\d/g) || []).map(Number);
    return y.length > 0 && Math.max(...y) <= 2024;
  }

  function parsePost(block, date) {
    const field = (names) => {
      const m = new RegExp("^[^\\w\\n]*(?:" + names + ")\\s*(?:[-–—:]+)\\s*(.+)$", "im").exec(block);
      return m ? m[1].replace(/\*+/g, "").trim() : "";
    };
    const company = field("Company(?: Name)?"), title = field("Role|Position|Job Title|Profile");
    if (!company || !title) return null;
    const batch = field("Batch|Eligible Batch|Passout"), location = field("Location|Job Location");
    const money = /^[^\w\n]*(Stipend|CTC|Salary|Package|Pay)\s*[-–—:]+\s*(.+)$/im.exec(block);
    const lines = block.split("\n");
    const at = lines.findIndex((l) => /^[^\w]*(how to apply|apply (here|link|now|at))\b/i.test(l));
    const how = (at < 0 ? lines : lines.slice(at)).join("\n").replace(/^[^\w]*how to apply\s*:?\s*/i, "");
    const url = (/https?:\/\/[^\s<>"]+/i.exec(how) || [""])[0].replace(/[).,]+$/, "");
    const mail = url ? "" : (/[\w.+-]+@[\w-]+(?:\.[\w-]+)+/.exec(how) || [""])[0];
    const subject = (/subject\s*(?:line)?\s*:?\s*["“']([^"”'\n]+)["”']/i.exec(how) || [])[1];
    const body = lines.slice(0, at < 0 ? lines.length : at)
      .filter((l) => !/^[^\w\n]*(Company(?: Name)?|Role|Position|Job Title|Profile|Batch|Eligible Batch|Passout|Stipend|CTC|Salary|Package|Pay|Location|Job Location)\s*[-–—:]/i.test(l));
    // A link is followed by its preview text, which repeats the post; a mail address is part of the instructions.
    const steps = at < 0 || url ? "" : how.trim();
    const details = (body.join("\n").trim() + (steps ? "\n\nHow to apply:\n" + steps : "")).trim();
    const intern = /\bintern(ship)?\b|trainee/i.test(title) || /stipend/i.test((money || [])[1] || "");
    return {
      title, company, location: location || "Location not listed", category: categoryOf(title),
      experience_text: batch ? "Batch " + batch.replace(/\s*\/\s*/g, "/") : "",
      salary_text: money ? money[2].trim().replace(/^(?=\d)/, "₹") : "", salary_min_monthly_inr: money ? pay(money[2]) : null,
      job_type: intern ? "Internship" : "", apply_url: url, apply_email: mail, apply_subject: subject || "",
      details, needs_exp: wantsExperience(details, batch), first_seen: date, source: "Referral group", referral: true,
    };
  }

  function parseText(text, date) {
    const t = String(text || "").replace(/\r\n?/g, "\n").replace(/[​‎‏﻿]/g, "").replace(/ /g, " ")
      .replace(/^.*\breferral alert\b.*$/gim, "");
    return t.split(/^(?=[^\w\n]*Company(?: Name)?\s*[-–—:])/im).map((b) => parsePost(b, date)).filter(Boolean);
  }

  /* Accepts pasted text, or the contents of Telegram Desktop's result.json. Oldest first. */
  function parse(input, today) {
    let data = null;
    if (/^\s*\{/.test(input)) { try { data = JSON.parse(input); } catch (e) { /* plain text */ } }
    if (!data || !Array.isArray(data.messages)) return parseText(input, today);
    const flat = (t) => Array.isArray(t) ? t.map((p) => typeof p === "string" ? p : p.href || p.text || "").join("") : String(t || "");
    return data.messages.flatMap((m) => parseText(flat(m.text), String(m.date || today).slice(0, 10)));
  }

  root.Referrals = { parse };
  if (typeof module !== "undefined") module.exports = { parse };
})(typeof window !== "undefined" ? window : globalThis);
