"""No bar_framework module reads the global WG (tests/check_module_wg.py): in --server single it is nil there."""
import os, subprocess, sys, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class ModuleWGTests(unittest.TestCase):
    def test_framework(self):
        r = subprocess.run([sys.executable, os.path.join("tests", "check_module_wg.py")], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()
