"""Check the external Spec Kit log format at the Python ingestion boundary."""

import unittest

from workflows import landing


class SpecKitLogs(unittest.TestCase):
    def test_original_task_ends_at_its_first_push(self):
        log = '{"sha":"abcd","tasks":["T032"]}'
        pushes = ('["git-push-execute","2026-12-28T07:33:04.661525+00:00"]\\n'
                  '["git-push-execute","2026-12-28T07:53:36.183187+00:00"]')
        self.assertEqual(landing("T032", log, pushes, "abc"),
                         ("abcd", "2026-12-28T07:33:04.661525+00:00"))
        with self.assertRaises(ValueError):
            landing("T037", log, pushes, "abc")
        with self.assertRaises(ValueError):
            landing("T032", log, "", "abc")


if __name__ == "__main__":
    unittest.main()
