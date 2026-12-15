#!/usr/bin/env python3
"""tools/build.py — 统一入口，所有项目共用

用法:
    python3 tools/build.py <project_dir> [version] [选项]

位置参数:
    project_dir        项目目录（如 projects/ci-test）
    version            可选；手动指定版本号，覆盖版本检测（等价 workflow_dispatch.inputs.version）

选项:
    --test, -t         测试模式：强制构建、不发布、不做 skip 检查
    --dry-run, -n      仅打印命令，不执行（零副作用）
    --versions, -V     仅获取并输出版本号（stdout 纯数据，每行一个），不做其他事
    --release          构建后发布 GitHub Release 到 release.repo（生产模式）

默认（无选项）: 检测版本 → release 已存在则跳过 → 仅构建，不发布。
--test 与 --release 互斥。
"""

import argparse
import glob
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent

# 版本号白名单：不允许空串、"null"、空白与 shell 敏感字符
VERSION_RE = re.compile(r"^[0-9A-Za-z][0-9A-Za-z._+-]*$")


# ── 配置加载 ────────────────────────────────────────────────────────


def load_global() -> dict:
    path = ROOT / "config.yml"
    return yaml.safe_load(path.read_text()) if path.is_file() else {}


def load_config(project_dir: Path) -> dict:
    cfg_path = project_dir / "config.yml"
    if not cfg_path.is_file():
        sys.exit(f"❌ Error: config.yml not found in {project_dir}")
    cfg = yaml.safe_load(cfg_path.read_text()) or {}

    name = (cfg.get("project") or {}).get("name")
    if not name:
        sys.exit("❌ Error: project.name is required in config.yml")
    if name != project_dir.name:
        sys.exit(f"❌ Error: project.name ({name}) != directory name ({project_dir.name})")
    if "version_source" not in cfg:
        sys.exit("❌ Error: version_source is required in config.yml")
    return cfg


def release_defaults(cfg: dict, global_cfg: dict) -> dict:
    """release 段全省略时的默认值"""
    name = cfg["project"]["name"]
    org = global_cfg.get("release_org", "loongarch64-releases")
    rel = dict(cfg.get("release") or {})
    rel.setdefault("repo", f"{org}/{name}")
    rel.setdefault("tag", "{version}")
    rel.setdefault("title", "{version}")
    rel.setdefault("assets", "dists/{version}/*")
    return rel


# ── 版本检测 ────────────────────────────────────────────────────────


def github_latest_tag(repository: str) -> str:
    """内置检测：GitHub releases/latest，带认证调用 + 输出校验"""
    url = f"https://api.github.com/repos/{repository}/releases/latest"
    req = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "release-ci-automation",
        },
    )
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = json.load(resp)
    tag = data.get("tag_name")
    if not isinstance(tag, str) or not tag or tag == "null":
        sys.exit(f"❌ Error: bad tag_name from {url}: {tag!r}")
    return tag


def script_versions(project_dir: Path, script: str) -> list:
    """自定义检测：脚本 stdout 即版本列表，每行一个（只输出纯数据）"""
    out = subprocess.run(
        ["bash", str(project_dir / script)],
        capture_output=True, text=True, check=True,
    ).stdout
    return [line.strip() for line in out.splitlines() if line.strip()]


def detect_versions(project_dir: Path, cfg: dict) -> list:
    vs = cfg["version_source"]
    vtype = vs.get("type")

    if vtype == "script":
        raw = script_versions(project_dir, vs["script"])
    elif vtype == "github_releases":
        if not vs.get("repository"):
            sys.exit("❌ Error: version_source.repository is required (type=github_releases)")
        raw = [github_latest_tag(vs["repository"])]
    else:
        sys.exit(f"❌ Error: unknown version_source.type: {vtype!r}")

    versions = []
    for r in raw:
        v = r
        if vs.get("tag_regex"):
            m = re.match(vs["tag_regex"], r)
            if not m:
                sys.exit(f"❌ Error: tag {r!r} does not match tag_regex {vs['tag_regex']!r}")
            v = m.group(1) if m.groups() else m.group(0)
        if not VERSION_RE.match(v) or v == "null":
            sys.exit(f"❌ Error: invalid version {v!r} (from {r!r})")
        if v in (vs.get("exclude") or []):
            continue
        versions.append(v)

    if not versions:
        sys.exit("❌ Error: no versions detected")
    return versions


# ── 执行原语 ────────────────────────────────────────────────────────


def run_cmd(cmd: list, dry_run: bool) -> None:
    print("+", shlex.join(cmd))
    if not dry_run:
        subprocess.run(cmd, check=True)


def release_exists(repo: str, tag: str) -> bool:
    return subprocess.run(
        ["gh", "release", "view", tag, "--repo", repo],
        capture_output=True,
    ).returncode == 0


def do_build(project_dir: Path, name: str, version: str, dry_run: bool,
             entry: str = "") -> None:
    """构建约定（默认，不在 config 中出现）：
    docker build -t {name}-builder -f Dockerfile.build .
    docker run … {name}-builder /bin/bash /workspace/process_version.sh {version}

    build.entry 覆盖时：宿主机直接执行 bash <entry> {version}，项目自管
    工具链/容器用法（如自身以 docker 构建的项目）。契约不变：产物落
    dists/{version}/，平铺为文件。
    """
    if entry:
        script = project_dir / entry
        if not dry_run and not script.is_file():
            sys.exit(f"❌ Error: entry not found: {script}")
        run_cmd(["bash", str(script), version], dry_run)
        return

    image = f"{name}-builder"
    for f in ("Dockerfile.build", "process_version.sh"):
        if not dry_run and not (project_dir / f).is_file():
            sys.exit(f"❌ Error: {f} not found in {project_dir}")
    run_cmd(["docker", "build", "-t", image,
             "-f", str(project_dir / "Dockerfile.build"), str(project_dir)], dry_run)
    run_cmd(["docker", "run", "--rm",
             "-v", f"{project_dir}:/workspace",
             "-e", f"VERSION={version}",
             image, "/bin/bash", "/workspace/process_version.sh", version], dry_run)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def write_manifest(cfg: dict, rel: dict, version: str, assets: list) -> str:
    """构建清单（manifest.json）：随 release 一起发布的产物清单，供刮削。
    在 glob 产物之后生成，只列真实产物（不含清单自身）。返回文件路径
    （临时目录内固定名 manifest.json，gh release create 按 basename 上传）。
    """
    manifest = {
        "schema_version": 1,
        "project": cfg["project"]["name"],
        "version": version,
        "tag": rel["tag"].format(version=version),
        "repo": rel["repo"],
        "upstream": (cfg.get("version_source") or {}).get("repository", ""),
        "arch": "loongarch64",
        "build_time": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "artifacts": [
            {
                "name": os.path.basename(a),
                "size": os.path.getsize(a),
                "sha256": sha256_file(a),
            }
            for a in assets
        ],
    }
    tmpdir = tempfile.mkdtemp(prefix="release-manifest-")
    path = os.path.join(tmpdir, "manifest.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    return path

def do_release(project_dir: Path, cfg: dict, rel: dict, version: str, dry_run: bool) -> None:
    tag = rel["tag"].format(version=version)
    title = rel["title"].format(version=version)
    assets_pattern = str(project_dir / rel["assets"].format(version=version))
    assets = sorted(glob.glob(assets_pattern))
    if not assets and not dry_run:
        sys.exit(f"❌ Error: no assets match {assets_pattern}")
    # 构建清单随 release 发布（--dry-run 零副作用：不生成、不上传）
    extra = [write_manifest(cfg, rel, version, assets)] if not dry_run else []
    run_cmd(["gh", "release", "create", tag,
             "--repo", rel["repo"],
             "--title", title,
             "--notes", f"Automated build for {tag}",
             *assets, *extra], dry_run)


# ── 主流程 ──────────────────────────────────────────────────────────


def main() -> None:
    ap = argparse.ArgumentParser(description="统一构建入口")
    ap.add_argument("project_dir", help="项目目录（如 projects/ci-test）")
    ap.add_argument("version", nargs="?", help="手动指定版本号（覆盖版本检测）")
    ap.add_argument("-t", "--test", action="store_true", help="测试模式：强制构建、不发布")
    ap.add_argument("-n", "--dry-run", action="store_true", help="仅打印命令（零副作用）")
    ap.add_argument("-V", "--versions", action="store_true", help="仅输出版本号")
    ap.add_argument("--release", action="store_true", help="构建后发布 GitHub Release")
    args = ap.parse_args()

    if args.test and args.release:
        sys.exit("❌ Error: --test 与 --release 互斥")

    project_dir = (ROOT / args.project_dir).resolve()
    if not project_dir.is_dir():
        sys.exit(f"❌ Error: project dir not found: {project_dir}")

    cfg = load_config(project_dir)
    global_cfg = load_global()
    rel = release_defaults(cfg, global_cfg)
    name = cfg["project"]["name"]
    entry = (cfg.get("build") or {}).get("entry", "")

    # 版本解析：手动指定 > version_source（脚本覆盖内置检测）
    versions = [args.version] if args.version else detect_versions(project_dir, cfg)

    if args.versions:
        for v in versions:
            print(v)
        return

    for version in versions:
        tag = rel["tag"].format(version=version)

        if not args.test and release_exists(rel["repo"], tag):
            print(f"Release {tag} already exists in {rel['repo']}. Skipping.")
            continue

        do_build(project_dir, name, version, args.dry_run, entry)

        if args.release:
            do_release(project_dir, cfg, rel, version, args.dry_run)


if __name__ == "__main__":
    main()
