from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

import updates


class UpdateTests(unittest.TestCase):
    def test_versions(self):
        self.assertIsNotNone(updates.components(updates.CURRENT))
        self.assertEqual(updates.compare("0.9.0", "v0.10.0"), "새 버전 v0.10.0이 있어요.")
        self.assertEqual(updates.compare("1.0.0", "v1.0.0"), "최신 버전이에요.")
        self.assertEqual(updates.compare("2.0.0", "v1.9.0"), "설치된 버전이 더 최신이에요.")
        for tag in ["v1", "v1.2.0-rc1", "0.4.0", "v1.2.03", "v1.2.-1"]:
            self.assertEqual(updates.compare("0.1.0", tag), updates.UNAVAILABLE)

    @patch.dict("os.environ", {"ProgramFiles": "test"})
    @patch.object(Path, "is_file", return_value=True)
    @patch("subprocess.run")
    def test_cli(self, run, exists):
        run.return_value.stdout = ("v"+updates.CURRENT+"\n").encode()
        self.assertEqual(updates.check(), "최신 버전이에요.")
        run.side_effect = subprocess.TimeoutExpired("gh", 12)
        self.assertEqual(updates.check(), updates.UNAVAILABLE)
