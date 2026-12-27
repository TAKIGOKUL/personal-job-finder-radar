"""Shares the scraper's title rules with the app: python3 tool/scraper_rules.py > lib/scraper_rules.g.dart"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scraper"))
import radar  # noqa: E402

out = {"cats": [[n, p] for n, p in radar.CATS], **{k: getattr(radar, v).pattern for k, v in
       {"nonTech": "NON_TECH", "senior": "SENIOR", "fresh": "FRESH"}.items()}}
text = json.dumps(out, indent=1, ensure_ascii=False)
assert "'''" not in text
print("// Generated from scraper/radar.py by tool/scraper_rules.py. Do not edit.\nconst scraperRulesJson = r'''\n" + text + "\n''';")
