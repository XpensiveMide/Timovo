import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class InlineJavaScriptSyntaxTests(unittest.TestCase):
    def test_all_inline_classic_scripts_parse_with_node(self):
        index = (ROOT / "index.html").read_text(encoding="utf-8")
        scripts = []

        for match in re.finditer(r"<script\\b([^>]*)>([\\s\\S]*?)</script>", index, re.IGNORECASE):
            attributes, source = match.group(1), match.group(2)
            if re.search(r"\\bsrc\\s*=", attributes, re.IGNORECASE):
                continue
            script_type = re.search(r"""\\btype\\s*=\\s*["']([^"']+)["']""", attributes, re.IGNORECASE)
            if script_type and script_type.group(1).lower() not in ("text/javascript", "application/javascript", "module"):
                continue
            if source.strip():
                scripts.append(source)

        self.assertTrue(scripts, "Expected at least one inline JavaScript block in index.html")
        node = shutil.which("node")
        self.assertIsNotNone(node, "Node.js must be available in the CI runner for JavaScript syntax checks")

        for number, source in enumerate(scripts, start=1):
            with self.subTest(inline_script=number):
                with tempfile.NamedTemporaryFile("w", suffix=".js", encoding="utf-8", delete=False) as handle:
                    handle.write(source)
                    path = handle.name
                try:
                    result = subprocess.run(
                        [node, "--check", path],
                        capture_output=True,
                        text=True,
                        check=False,
                    )
                    self.assertEqual(
                        result.returncode,
                        0,
                        f"Inline script {number} has a JavaScript syntax error:\\n{result.stderr}",
                    )
                finally:
                    Path(path).unlink(missing_ok=True)


if __name__ == "__main__":
    unittest.main()
