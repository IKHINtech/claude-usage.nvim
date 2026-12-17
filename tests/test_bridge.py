import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

BASE = Path(__file__).resolve().parents[1]
SCRIPT = BASE / "scripts/statusline.py"
spec = importlib.util.spec_from_file_location("bridge", SCRIPT)
bridge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bridge)

class BridgeTests(unittest.TestCase):
    def test_filter(self):
        data = {"rate_limits":{"five_hour":{"used_percentage":42,"resets_at":2000},
                               "seven_day":{"used_percentage":68}},
                "context_window":{"used_percentage":31,"context_window_size":200000},
                "workspace":{"project_dir":"."},
                "model":{"display_name":"Sonnet"}, "access_token":"secret",
                "transcript_path":"/secret.jsonl","prompt":"private"}
        result = bridge.snapshot(data,1000)
        self.assertEqual(result["five_hour"]["used_percentage"],42)
        self.assertEqual(result["context"]["size"],200000)
        self.assertEqual(result["updated_at"],1000)
        serialized = json.dumps(result)
        for forbidden in ("secret","private","transcript_path","access_token"):
            self.assertNotIn(forbidden,serialized)
    def test_invalid_fields(self):
        result = bridge.snapshot({"rate_limits":{"five_hour":{"used_percentage":True},
                         "seven_day":{"used_percentage":101}},
                         "context_window":{"used_percentage":float("nan")}},1)
        self.assertEqual(result,{"schema":1,"updated_at":1})
    def test_cli_and_atomic_replace(self):
        with tempfile.TemporaryDirectory() as directory:
            for pct in (5, 23):
                run = subprocess.run([sys.executable,str(SCRIPT),"--cache-dir",directory],
                    input=json.dumps({"session_id":"abc","rate_limits":{"five_hour":{"used_percentage":pct}}}),
                    text=True,capture_output=True,check=True)
                self.assertEqual(run.stdout.strip(),f"5h {pct}%")
                files = list(Path(directory).iterdir())
                self.assertEqual(len(files),1)
                self.assertEqual(json.loads(files[0].read_text())["five_hour"]["used_percentage"],pct)
    def test_profile_binding(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            personal=root/"personal"; work=root/"work"; cache=root/"cache"
            personal.mkdir(); work.mkdir()
            args=[sys.executable,str(SCRIPT),"--cache-dir",str(cache),"--profile-id","work-hash","--config-dir",str(work)]
            payload=json.dumps({"session_id":"abc","rate_limits":{"five_hour":{"used_percentage":42}}})
            env={**os.environ,"CLAUDE_CONFIG_DIR":str(personal)}
            run=subprocess.run(args,input=payload,text=True,capture_output=True,check=True,env=env)
            self.assertIn("mismatch",run.stdout)
            self.assertFalse(cache.exists())
            env["CLAUDE_CONFIG_DIR"]=str(work)
            run=subprocess.run(args,input=payload,text=True,capture_output=True,check=True,env=env)
            self.assertEqual(run.stdout.strip(),"5h 42%")
            result=json.loads(next(cache.iterdir()).read_text())
            self.assertEqual(result["profile_id"],"work-hash")
            self.assertNotIn("config_dir",result)
    def test_oversized_and_deep_payload(self):
        with tempfile.TemporaryDirectory() as directory:
            for raw in (b" " * (8*1024*1024+1), b"["*2000+b"]"*2000):
                result = subprocess.run([sys.executable,str(SCRIPT),"--cache-dir",directory],input=raw,capture_output=True,check=True)
                self.assertIn(b"unavailable",result.stdout)
                self.assertEqual(list(Path(directory).iterdir()),[])
    def test_malformed(self):
        with tempfile.TemporaryDirectory() as directory:
            run = subprocess.run([sys.executable,str(SCRIPT),"--cache-dir",directory],
                input="{",text=True,capture_output=True,check=True)
            self.assertIn("unavailable",run.stdout)
            self.assertEqual(list(Path(directory).iterdir()),[])
if __name__ == "__main__":
    unittest.main()
