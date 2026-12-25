"""The shared-state rule holds over bar_framework (tests/check_war_state.py: order-giving modules use war_state.lua, none reads a bare WG)."""
import os, subprocess, sys, unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class SharedStateRule(unittest.TestCase):
    def test_rule(self):
        r = subprocess.run([sys.executable, os.path.join("tests", "check_war_state.py")], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()
