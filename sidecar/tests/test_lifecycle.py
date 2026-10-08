import socket
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

MAIN = Path(__file__).parent.parent / "main.py"


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def test_sidecar_exits_when_stdin_closes(tmp_path):
    port = free_port()
    proc = subprocess.Popen(
        [sys.executable, MAIN, "--port", str(port), "--token", "t", "--data-dir", tmp_path, "--watch-stdin"],
        stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{port}/health", headers={"Authorization": "Bearer t"})
        for _ in range(100):
            try:
                assert urllib.request.urlopen(req).status == 200
                break
            except OSError:
                time.sleep(0.1)
        else:
            raise AssertionError("sidecar never answered /health")
        proc.stdin.close()
        assert proc.wait(timeout=5) == 0
    finally:
        proc.kill()
