#!/usr/bin/env python3
"""macOS integration test. Pass the two downloaded official DMGs, ego first."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

source = Path(__file__).resolve().parents[1] / "Install.command"
ego, gemini = [Path(arg).resolve(strict=True) for arg in sys.argv[1:]]
subprocess.run(["/bin/zsh", "-n", source], check=True)

# Keep the real mount, copy, signature, Gatekeeper, and MCP checks. Use a fresh
# home, two local DMGs, and capture GUI launch requests instead of opening apps.
with tempfile.TemporaryDirectory(prefix="Gemini 安装 验证 ") as work:
    root = Path(work)
    script = root / "Install.command"
    apps = root / "Applications"
    apps.mkdir()
    env = dict(os.environ, HOME=work, EGO_IMAGE=str(ego), GEMINI_IMAGE=str(gemini))
    text = source.read_text()
    assert "system_apps=/Applications\n" in text and "user_apps=\"$HOME/Applications\"" in text
    text = text.replace("system_apps=/Applications\n", r'''
system_apps="$HOME/No System Applications"
open() { print -r -- "$1" >> "$HOME/opened"; }
curl() {
  local url=${argv[-1]} image
  case "$url" in
    https://raw.githubusercontent.com/*)
      print 'DMG_URL_ARM64="https://cdn.ego.app/setup/macos/arm64/egolite-test.dmg"'
      return ;;
    https://cdn.ego.app/setup/macos/arm64/egolite-test.dmg) image=$EGO_IMAGE ;;
    https://gemini.google/download/mac/) image=$GEMINI_IMAGE ;;
    *) return 31 ;;
  esac
  print -r -- "$url" >> "$HOME/downloads"
  cp "$image" "${argv[-2]}"
}
''')

    def run(*args, ok=True, version=text):
        script.write_text(version)
        result = subprocess.run(["/bin/zsh", "-f", script, *args], env=env, input="",
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                timeout=200)
        assert (result.returncode == 0) == ok, result.stdout
        assert not list(apps.glob(".gemini-ego.*")), result.stdout
        return result.stdout

    assert "未找到" in run("--check", ok=False)
    assert "需要 Apple" in run(ok=False, version=text.replace("sysctl -n hw.optional.arm64", "print 0"))
    assert "macOS 15" in run(ok=False, version=text.replace("sw_vers -productVersion", "print 14.7"))
    assert not (root / "downloads").exists()
    collision = apps / "ego lite.app"
    collision.mkdir()
    (collision / "note").write_text("preserve")
    assert "原文件" in run(ok=False)
    assert (collision / "note").read_text() == "preserve"
    shutil.rmtree(collision)
    print("PASS  Compatibility, check-only mode, preservation of existing paths", flush=True)

    output = run(ok=False, version=text.replace("ego_team=JGQLC6YQYJ", "ego_team=TESTONLY00"))
    assert "签名验证失败" in output and not collision.exists(), output
    assert not (root / "opened").exists()
    (root / "downloads").unlink()
    print("PASS  Wrong publisher rejected, nothing installed or opened", flush=True)

    output = run()
    print(output, flush=True)
    installed = [apps / "ego lite.app", apps / "Gemini.app"]
    assert (root / "opened").read_text().splitlines() == list(map(str, installed))
    assert "space_open 和 code_run" in output
    assert f'"{installed[0]}/Contents/Frameworks/ego Framework.framework/Helpers/ego-browser-mcp"' in output
    assert len((root / "downloads").read_text().splitlines()) == 2
    print("PASS  Two signed official DMGs, local MCP handshake, per-user path", flush=True)

    before = [app.stat().st_ino for app in installed]
    assert run("--check").count("已安装，保留") == 2
    assert len((root / "opened").read_text().splitlines()) == 2
    assert run().count("已安装，保留") == 2
    assert [app.stat().st_ino for app in installed] == before
    assert len((root / "downloads").read_text().splitlines()) == 2
    print("PASS  Second run and check-only run keep the same apps without new downloads", flush=True)

    trash = root / "Trash"
    trash.mkdir()
    for app in installed:
        app.rename(trash / app.name)
    assert not list(apps.iterdir()) and "未找到" in run("--check", ok=False)
    print("PASS  Removal of the two test copies leaves the installation directory empty")
