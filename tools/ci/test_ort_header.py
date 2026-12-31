import hashlib
import importlib.util
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

MODULE = Path(__file__).resolve().parents[2] / "AVS-Next/Core/native_voice/ort_header278.py"
spec = importlib.util.spec_from_file_location("ci_ort_header", MODULE)
header = importlib.util.module_from_spec(spec)
spec.loader.exec_module(header)


class OrtHeaderTest(unittest.TestCase):
    def test_fixed_raw_header_pin_and_cache(self):
        supported = b"#define ORT_API_VERSION 17\nOrtGetApiBase\n" + b"x" * 60000
        blob = hashlib.sha1(b"blob " + str(len(supported)).encode() + b"\0" + supported).hexdigest()

        class Source(io.BytesIO):
            def geturl(self):
                return header.URL

        with tempfile.TemporaryDirectory() as tmp, patch.multiple(
            header, SIZE=len(supported), SHA256=hashlib.sha256(supported).hexdigest(), BLOB=blob
        ), patch.object(header.urllib.request, "urlopen", return_value=Source(supported)) as fetch:
            target = header.prepare(tmp)
            request = fetch.call_args.args[0]
            self.assertEqual(request.full_url, header.URL)
            self.assertTrue(header.URL.startswith("https://raw.githubusercontent.com/"))
            self.assertIn(header.COMMIT, header.URL)
            self.assertIsNone(request.get_header("Authorization"))
            self.assertEqual((target / header.NAME).read_bytes(), supported)
            self.assertEqual(header.prepare(tmp), target)
            self.assertEqual(fetch.call_count, 1)
            with self.assertRaisesRegex(ValueError, "SHA256"):
                header.check_pinned(supported[:-1] + b"?")
