"""Run: python3 -m unittest tests/test_deadlines.py"""
import datetime as dt
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scraper"))
import radar  # noqa: E402

REF = dt.date(2026, 12, 7)


class Deadlines(unittest.TestCase):
    def test_formats(self):
        for text, want in [
            ("2026-12-10", "2026-12-10"), ("2026-12-10T23:54:00+05:30", "2026-12-10"),
            ("10th December 2026", "2026-12-10"), ("10 Dec", "2026-12-10"), ("10-Dec-26", "2026-12-10"),
            ("December 10, 2026", "2026-12-10"), ("Dec 10th", "2026-12-10"),
            ("10/12/2026", "2026-12-10"), ("10.12.26", "2026-12-10"),  # day first, as written in India
            ("5 Jan", "2027-01-05"),  # no year: the next 5 January
            ("2 Dec", "2026-12-02"),  # a few days ago stays this year, so it expires
            ("ASAP", None), ("31 Feb", None), ("10 Dec 2019", None),
        ]:
            with self.subTest(text=text):
                self.assertEqual(radar.to_date(text, REF), want)

    def test_found_in_posts(self):
        self.assertEqual(radar.deadline_in("Batch: 2026\nLast Date to Apply: 15th Dec\nApply: https://x.example", REF), "2026-12-15")
        self.assertEqual(radar.deadline_in("Walk-in Date – 12/12/2026, 10 AM", REF), "2026-12-12")
        self.assertEqual(radar.deadline_in("Apply before Jan 3 2027", REF), "2027-01-03")
        self.assertEqual(radar.deadline_in("Walk-in on 12th Dec, 10 AM", REF), "2026-12-12")
        self.assertEqual(radar.deadline_in("Hiring drive: Wednesday 18 – Friday 20 December 2026", REF), "2026-12-20")
        self.assertIsNone(radar.deadline_in("Experience: 0-2 years\nCTC: 4 LPA", REF))

    def test_make_cleans_deadline(self):
        j = radar.make("Software Engineer Intern", "Example", "Kochi", "https://x.example", "Telegram @x", REF, deadline="15th Dec")
        self.assertEqual(j["deadline"], "2026-12-15")
        j = radar.make("Software Engineer Intern", "Example", "Kochi", "https://x.example", "Gmail", REF, deadline="soon")
        self.assertNotIn("deadline", j)


if __name__ == "__main__":
    unittest.main()
