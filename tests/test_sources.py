"""Run: python3 -m unittest tests/test_sources.py"""
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scraper"))
import radar  # noqa: E402


class Sources(unittest.TestCase):
    def test_data_science_is_tech(self):
        for t in ("Analyst - Data Science", "Data Scientist", "Junior Data Scientists"):
            self.assertEqual(radar.category(t), "AI/ML", t)

    def test_wider_roles(self):
        for want, titles in {
            "DevOps/Cloud": ("Linux Administrator", "Junior Linux Engineer", "Cloud Developer", "System Administrator", "Network Administrator Trainee"),
            "Design": ("UI/UX Designer", "UI UX Designer Intern", "Graphic Designer cum Video Editor Intern", "Product Designer", "Graphic Designer – AI & Creative Production",
                       "User Experience Design Internship", "Creative Designer & Video Editor", "Web Designer"),
            "Product": ("Product Analyst", "Business Analyst Internship", "Product Coordinator & Analyst", "Sales Business Analyst"),
            "Software Dev": ("Junior Engineer", "Jr. Engineer", "Junior Software Engineer"),
            "Data": ("Data Analyst",),
            "Web Dev": ("UI Developer", "Frontend Developer (UI/UX)"),
            "Other": ("Junior Engineer– Rebar Detailing", "Junior Civil Engineer", "Junior Engineer - Civil", "Associate Engineer Pcb Design", "Junior Design Engineer", "Product Design Engineer", "Physical Design Engineer", "FAÇADE SYSTEM DESIGNER",
                      "Fashion Designer", "Interior Designer", "Product Manager", "Sales Executive", "Research Analyst", "Production Designer"),
        }.items():
            for t in titles:
                self.assertEqual(radar.category(t), want, t)

    def test_junior_engineer_of_another_trade(self):
        j = lambda desc: radar.make("Junior Engineer", "Example", "Kochi", "https://example.com/1", "Infopark Jobs", desc=desc)["category"]
        self.assertEqual(j("Site supervision, civil works"), "Other")
        self.assertEqual(j("Build and test web services"), "Software Dev")

    def test_junior_titles(self):
        for t in ("SDE I", "Software Engineer 1", "Software Engineer, Intern", "Associate SDE", "Graduate Engineer"):
            self.assertTrue(radar.JUNIOR_TITLE.search(t), t)
        for t in ("SDE II", "Software Engineer", "Internal Tools Engineer", "International Sales"):
            self.assertFalse(radar.JUNIOR_TITLE.search(t), t)

    def test_picks_are_valid_and_carry_no_private_links(self):
        picks = json.loads((ROOT / "config" / "picks.json").read_text())
        jobs = radar.src_picks()
        self.assertEqual(len(jobs), len(picks))
        for j in jobs:
            self.assertEqual(radar.scrub_url(j["apply_url"]), j["apply_url"])
            self.assertNotEqual(j["category"], "Other", j["title"])
            self.assertIsNot(j.get("is_fresher"), False, j["title"])


if __name__ == "__main__":
    unittest.main()
