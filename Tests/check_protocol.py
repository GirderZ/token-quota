"""用独立的模拟 CLI 验证两端协议，不接触本机账号。"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def server():
    def reply(method, result):
        request = json.loads(input())
        assert request["method"] == method
        if method == "initialize":
            client = request["params"]["clientInfo"]
            assert client["version"] == os.environ["TEST_VERSION"]
            assert client["title"] == "TokenQuota"
            assert client["name"] == ("token_quota_windows" if os.name == "nt" else "token_quota_macos")
        if method == "account/read":
            assert request["params"] == {"refreshToken": False}
            Path(os.environ["TEST_MARKER"]).touch()
        print('{"method":"notice"}')
        print(json.dumps({"id": request["id"], "result": result}), flush=True)

    reply("initialize", {})
    assert json.loads(input())["method"] == "initialized"
    if os.environ.get("TEST_DISCONNECT") == "1":
        assert json.loads(input())["method"] == "account/rateLimits/read"
        Path(os.environ["TEST_MARKER"]).touch()
        return
    reply("account/rateLimits/read", {"rateLimits": {
        "primary": {"usedPercent": 100, "windowDurationMins": 10080},
        "secondary": {"usedPercent": 24, "windowDurationMins": 300}
    }})
    reply("account/read", {"account": {"planType": "plus"}})


def check(app):
    with tempfile.TemporaryDirectory() as folder:
        windows = os.name == "nt"
        cli = Path(folder, "mock cli.cmd" if windows else "mock cli")
        marker = Path(folder, "done")
        command = f'"{sys.executable}" "{Path(__file__).resolve()}" --mock'
        cli.write_text(("@echo off\n" if windows else "#!/bin/sh\nexec ") + command + "\n")
        cli.chmod(0o700)
        env = dict(os.environ, CODEX_BADGE_CLI=str(cli), TEST_MARKER=str(marker),
                   TEST_VERSION=Path("VERSION").read_text().strip())
        run = subprocess.run([app, "--probe"], env=env, capture_output=True, text=True, timeout=40)
        assert run.returncode == 0 and marker.exists(), "模拟 CLI 请求未完成"
        if windows:
            assert run.stdout.strip() == "300=76%,10080=0%", "Windows 读数错误"
        else:
            assert [w["remaining"] for w in json.loads(run.stdout)["windows"]] == ["76%", "0%"]
        marker.unlink()
        failed = subprocess.run([app, "--probe"], env=dict(env, TEST_DISCONNECT="1"),
                                capture_output=True, timeout=15)
        assert marker.exists() and failed.returncode == 1 and not failed.stdout, "断线不应返回额度"
        if windows and os.environ.get("CI") == "true":
            marker.unlink()
            with subprocess.Popen([app], env=env) as desktop:
                try:
                    for _ in range(100):
                        if marker.exists() or desktop.poll() is not None:
                            break
                        time.sleep(0.1)
                    time.sleep(1)
                    assert marker.exists() and desktop.poll() is None, "托盘启动或首次同步失败"
                finally:
                    desktop.terminate()
        print("PASS")


if __name__ == "__main__":
    server() if sys.argv[1] == "--mock" else check(sys.argv[1])
