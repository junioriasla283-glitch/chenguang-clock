#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
辰光时钟应用内更新发布脚本（默认只预演，不真正上传/发布）。

它做的事：
  1. 从 pubspec.yaml 读版本名和构建号（versionName + versionCode）；
  2. 计算 APK 大小和 SHA-256；
  3. 加 --upload 时把 APK 传到 Gitee 的 Release 附件，拿到公开直链；
  4. 生成 App 检测用的 version.json（主下载地址指向本桶 COS 直链，
     备用地址指向 Gitee Release 附件）；
  5. 最后把 version.json 传到腾讯云 COS 的 chenguang-release/ 前缀。

为什么主地址改成腾讯云 COS：Gitee 附件单连接只有 1~2MB/s，COS 走腾讯云
CDN 实测快 6 倍以上，而且支持 Range 分段（App 可以 4 路并发，实测 15MB/s）。
COS 默认域名禁止分发 .apk（GET 403），所以桶里存成 .xxx.apk.bin，
App 下载后自己落盘成 .apk 再装。Gitee 附件继续保留为备用地址 apk_url_backup，
COS 万一出问题 App 会自动切过去。

为什么 version.json 最后传：清单一覆盖，所有打开 App 的人都会收到更新提示；
必须保证那时 APK 已经传完、并且刚被真机式下载验证过。

用法示例：
  # 只生成清单和上传计划，不动云端：
  python3 tools/publish_update.py --apk build/app/outputs/flutter-apk/app-release.apk --notes notes.txt

  # 确认无误后真正发布：
  python3 tools/publish_update.py --notes notes.txt --upload

  # 多语言更新说明（JSON：{"zh":"...","en":"..."}）：
  python3 tools/publish_update.py --notes-json notes.json --upload

注意：调试/自测版本不要加 --upload。只有明确要对用户发布时才上传。
"""

import argparse
import hashlib
import json
import os
import re
import sys
from datetime import datetime

import requests

DEFAULT_BUCKET_DOMAIN = (
    "https://oled-clock-media-1567795587.cos.ap-guangzhou.myqcloud.com"
)
DEFAULT_PREFIX = "chenguang-release"
DEFAULT_COS_SCRIPT = "/home/user/cos.py"
DEFAULT_ENV_FILE = "/home/user/.gitee_music.env"
DEFAULT_GITEE_OWNER = "heyusheng1996"
DEFAULT_GITEE_REPO = "chenguang-clock"
GITEE_API = "https://gitee.com/api/v5"
HTTP_TIMEOUT = 300


def read_pubspec_version(root: str):
    path = os.path.join(root, "pubspec.yaml")
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^version:\s*([^\s#]+)", line)
            if m:
                raw = m.group(1)
                if "+" in raw:
                    name, code = raw.split("+", 1)
                    return name.strip(), int(code.strip())
                return raw.strip(), 0
    raise RuntimeError("没能从 pubspec.yaml 解析 version")


def sha256_of(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


# 清单里的更新说明有硬上限：老版本（b186 及以前）的弹窗说明区会把
# 「立即下载」挤出屏幕，说明写长一行都可能让用户点不到升级按钮。
# 实测（横屏 360dp + 字体放大 1.3）：三行以内、总字数 60 以内安全。
MAX_NOTES_LINES = 3
MAX_NOTES_LINE_CHARS = 24
MAX_NOTES_TOTAL_CHARS = 80


def check_notes_compact(notes, allow_long: bool) -> None:
    if allow_long or not isinstance(notes, dict):
        return
    text = notes.get("zh") or next((v for v in notes.values() if v), "")
    if not text:
        return
    lines = [ln for ln in str(text).splitlines() if ln.strip()]
    problems = []
    if len(lines) > MAX_NOTES_LINES:
        problems.append(f"{len(lines)} 行（上限 {MAX_NOTES_LINES} 行）")
    longest = max((len(ln) for ln in lines), default=0)
    if longest > MAX_NOTES_LINE_CHARS:
        problems.append(f"最长一行 {longest} 字（上限 {MAX_NOTES_LINE_CHARS} 字）")
    total = len(str(text).replace("\n", ""))
    if total > MAX_NOTES_TOTAL_CHARS:
        problems.append(f"总字数 {total}（上限 {MAX_NOTES_TOTAL_CHARS}）")
    if problems:
        raise RuntimeError(
            "清单更新说明太长：" + "；".join(problems) +
            "。老版本的更新弹窗会因此把「立即下载」挤出屏幕，用户就升不了级。"
            "请把详细说明放进 --notes-url 指向的网页，清单里只留三行以内的摘要；"
            "确实需要长假说明时加 --notes-long（仅对新版本安全）。"
        )


def load_notes(args):
    if args.notes_json:
        with open(args.notes_json, "r", encoding="utf-8") as f:
            data = json.load(f)
        if not isinstance(data, dict):
            raise RuntimeError("--notes-json 必须是 {语言: 文案} 的 JSON 对象")
        return data
    if args.notes:
        with open(args.notes, "r", encoding="utf-8") as f:
            text = f.read().strip()
        # 包成按语言分组，App 端其他语言会回退到中文。
        return {"zh": text} if text else ""
    return ""


def load_notes_full(args):
    path = getattr(args, "notes_full_json", "")
    if not path:
        return ""
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise RuntimeError("--notes-full-json 必须是 {语言: 文案} 的 JSON 对象")
    return data


def derive_short_notes(full):
    """从完整说明里截出给老客户端的短摘要：最多三行、每行不超过上限。"""
    if not isinstance(full, dict):
        return ""
    text = full.get("zh") or next((v for v in full.values() if v), "")
    if not text:
        return ""
    lines = [ln.strip() for ln in str(text).splitlines() if ln.strip()]
    out = []
    for ln in lines[:MAX_NOTES_LINES]:
        ln = ln[:MAX_NOTES_LINE_CHARS]
        out.append(ln)
    short = "\n".join(out)
    return short[:MAX_NOTES_TOTAL_CHARS]


def load_token(env_file: str) -> str:
    token = os.environ.get("GITEE_TOKEN", "").strip()
    if token:
        return token
    if os.path.exists(env_file):
        with open(env_file, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line.startswith("GITEE_TOKEN="):
                    return line.split("=", 1)[1].strip().strip("'\"")
    raise RuntimeError(
        f"缺少 Gitee 令牌：请设置环境变量 GITEE_TOKEN，或在 {env_file} 里写 GITEE_TOKEN=..."
    )


def gitee_create_or_get_release(session, token, owner, repo, tag, name, body):
    """建发行版；已存在同名 tag 就复用，返回 release dict。"""
    url = f"{GITEE_API}/repos/{owner}/{repo}/releases"
    payload = {
        "access_token": token,
        "tag_name": tag,
        "name": name,
        "body": body or "辰光时钟新版本更新。",
        "prerelease": False,
        "target_commitish": "master",
    }
    r = session.post(url, json=payload, timeout=HTTP_TIMEOUT)
    if r.status_code in (200, 201):
        data = r.json()
        print(f"  已创建发行版 {tag}（id={data.get('id')}）")
        return data
    # 已存在：拉回来复用
    r2 = session.get(
        f"{GITEE_API}/repos/{owner}/{repo}/releases/tags/{tag}",
        params={"access_token": token},
        timeout=HTTP_TIMEOUT,
    )
    if r2.status_code == 200:
        data = r2.json()
        print(f"  发行版 {tag} 已存在，复用（id={data.get('id')}）")
        return data
    raise RuntimeError(f"建发行版失败：HTTP {r.status_code} {r.text[:300]}")


def gitee_attach_apk(session, token, owner, repo, release, apk_path, asset_name):
    """把 APK 挂到发行版附件；同名附件已存在则跳过。"""
    release_id = release["id"]
    existing = {a.get("name") for a in (release.get("assets") or [])}
    if asset_name in existing:
        print(f"  附件 {asset_name} 已存在，跳过上传")
        return

    url = f"{GITEE_API}/repos/{owner}/{repo}/releases/{release_id}/attach_files"
    with open(apk_path, "rb") as fh:
        files = {
            "file": (asset_name, fh, "application/vnd.android.package-archive"),
        }
        r = session.post(
            url,
            params={"access_token": token},
            files=files,
            timeout=HTTP_TIMEOUT,
        )
    if r.status_code not in (200, 201):
        raise RuntimeError(f"上传附件失败：HTTP {r.status_code} {r.text[:300]}")
    print(f"  附件已上传：{asset_name}")


def verify_download(url: str, expect_size: int, expect_sha: str):
    """按真机方式完整下一遍：跟随跳转、不要登录态、核对大小与指纹。"""
    print("  正在按匿名下载方式复验直链（会完整下一遍）…")
    with requests.get(url, stream=True, timeout=HTTP_TIMEOUT) as r:
        if r.status_code != 200:
            raise RuntimeError(f"复验失败：HTTP {r.status_code}（{url}）")
        ctype = r.headers.get("content-type", "")
        h = hashlib.sha256()
        total = 0
        head = b""
        for chunk in r.iter_content(262144):
            if not chunk:
                continue
            if len(head) < 4:
                head += chunk[: 4 - len(head)]
            h.update(chunk)
            total += len(chunk)
    if head[:2] != b"PK":
        raise RuntimeError(f"复验失败：文件头不是 ZIP（{head[:4]!r}），可能下到登录页")
    if total != expect_size:
        raise RuntimeError(f"复验失败：大小 {total} ≠ 本地 {expect_size}")
    if h.hexdigest() != expect_sha:
        raise RuntimeError(f"复验失败：SHA-256 不一致（{h.hexdigest()}）")
    print(f"  复验通过：200 ｜ {ctype} ｜ {total} 字节 ｜ SHA-256 一致")
    return total


def cos_upload(cos_script: str, local_path: str, key: str):
    import subprocess

    cmd = [sys.executable, cos_script, "put", local_path, key]
    print("  $ " + " ".join(cmd))
    subprocess.run(cmd, check=True)


def main():
    parser = argparse.ArgumentParser(description="生成并（可选）发布辰光更新清单")
    parser.add_argument("--apk", default="build/app/outputs/flutter-apk/app-release.apk")
    parser.add_argument("--notes", help="纯文本更新说明文件（作为中文）")
    parser.add_argument("--notes-json", help="多语言更新说明 JSON 文件")
    parser.add_argument(
        "--notes-full-json",
        default="",
        help="完整更新说明 JSON（{语言: 文案}），写进 release_notes_full，App 弹窗完整展示",
    )
    parser.add_argument(
        "--notes-url",
        default="",
        help="完整更新说明网页地址（清单写 notes_url，App 弹窗里显示入口）",
    )
    parser.add_argument(
        "--notes-long",
        action="store_true",
        help="允许清单里写长假说明（只对 b187 以后安全，老版本会点不到下载按钮）",
    )
    parser.add_argument("--prefix", default=DEFAULT_PREFIX, help="COS key 前缀")
    parser.add_argument("--domain", default=DEFAULT_BUCKET_DOMAIN, help="清单所在桶域名")
    parser.add_argument("--cos-script", default=DEFAULT_COS_SCRIPT, help="cos.py 路径")
    parser.add_argument("--gh-owner", default="junioriasla283-glitch", help="GitHub 用户名（备用地址 2）")
    parser.add_argument("--gh-repo", default="chenguang-clock", help="GitHub 仓库名（备用地址 2）")
    parser.add_argument("--owner", default=DEFAULT_GITEE_OWNER, help="Gitee 用户名")
    parser.add_argument("--repo", default=DEFAULT_GITEE_REPO, help="Gitee 仓库名")
    parser.add_argument("--env-file", default=DEFAULT_ENV_FILE, help="含 GITEE_TOKEN 的私密文件")
    parser.add_argument("--tag", default="", help="发行版 tag，默认 v<版本>-b<构建号>")
    parser.add_argument("--asset", default="", help="APK 附件文件名（必须英文），默认按版本生成")
    parser.add_argument("--force", action="store_true", help="强制更新（不可跳过）")
    parser.add_argument(
        "--important",
        action="store_true",
        help="重大版本：App 弹窗换成强提示文案（仍允许以后再说，不强制）",
    )
    parser.add_argument("--min-code", type=int, default=0, help="最低支持构建号")
    parser.add_argument("--skip-verify", action="store_true", help="跳过下载复验（不建议）")
    parser.add_argument(
        "--no-manifest",
        action="store_true",
        help="只把 APK 传到 Gitee、不覆盖线上清单（先传包后放量，或自测时用）",
    )
    parser.add_argument(
        "--no-cos-apk",
        action="store_true",
        help="不往 COS 传安装包（主地址退回 Gitee，下载会慢）",
    )
    parser.add_argument("--upload", action="store_true", help="真正发布（默认只预演）")
    args = parser.parse_args()

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    apk_path = args.apk
    if not os.path.isabs(apk_path):
        apk_path = os.path.join(root, apk_path)

    if not os.path.exists(apk_path):
        print(f"[错误] 找不到 APK：{apk_path}", file=sys.stderr)
        sys.exit(2)

    version_name, version_code = read_pubspec_version(root)
    if version_code <= 0:
        print("[错误] pubspec 缺少 +versionCode，无法做更新比较", file=sys.stderr)
        sys.exit(2)

    size = os.path.getsize(apk_path)
    print(f"计算 SHA-256（约 {size / 1048576:.1f} MB）…")
    digest = sha256_of(apk_path)

    tag = args.tag or f"v{version_name}-b{version_code}"
    asset_name = args.asset or f"chenguang-clock-{version_name}-b{version_code}-arm64.apk"
    if not asset_name.isascii():
        print("[错误] 附件名必须是英文/数字，Gitee 直链里非 ASCII 容易出问题", file=sys.stderr)
        sys.exit(2)
    gitee_url = (
        f"https://gitee.com/{args.owner}/{args.repo}/releases/download/{tag}/{asset_name}"
    )
    gh_tag = f"v{version_name}"
    gh_url = (
        f"https://github.com/{args.gh_owner}/{args.gh_repo}/releases/download/"
        f"{gh_tag}/{asset_name}"
    )
    cos_apk_key = f"{args.prefix}/apk/chenguang-clock-{version_name}-b{version_code}-arm64.apk.bin"
    cos_apk_url = f"{args.domain}/{cos_apk_key}"
    use_cos_apk = not args.no_cos_apk
    apk_url = cos_apk_url if use_cos_apk else gitee_url
    manifest_key = f"{args.prefix}/version.json"
    manifest_url = f"{args.domain}/{manifest_key}"

    info = {
        "version_code": version_code,
        "version_name": version_name,
        "apk_url": apk_url,
        "apk_url_backup": gitee_url,
        "apk_url_backup2": gh_url,
        "file_size": size,
        "sha256": digest,
        "published_at": datetime.now().strftime("%Y-%m-%d"),
        "force_update": bool(args.force),
        "important": bool(args.important),
        "min_supported_code": args.min_code,
        "release_notes": load_notes(args),
        "release_notes_full": load_notes_full(args),
        "notes_url": args.notes_url,
    }
    # 老版本只认短说明，没写就得从长说明里自动截几行，否则弹窗还是会被撑爆。
    if not info["release_notes"] and info["release_notes_full"]:
        info["release_notes"] = derive_short_notes(info["release_notes_full"])
    check_notes_compact(info["release_notes"], args.notes_long)

    out_dir = os.path.join(root, "build", "update")
    os.makedirs(out_dir, exist_ok=True)
    manifest_local = os.path.join(out_dir, "version.json")
    with open(manifest_local, "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=2)

    print("\n===== version.json =====")
    print(json.dumps(info, ensure_ascii=False, indent=2))
    print("========================\n")
    print(f"清单已写到本地：{manifest_local}")

    if not args.upload:
        print("【预演模式】未上传。确认无误后加 --upload 执行：")
        if use_cos_apk:
            print(f"  1) APK 传 COS   -> {cos_apk_key}（存成 .apk.bin 绕开默认域名限制）")
        print(f"  2) APK 传 Gitee -> {args.owner}/{args.repo} @ {tag} / {asset_name}（备用地址）")
        print(f"  3) 复验直链    -> {apk_url}")
        print(f"  备用地址 2      -> {gh_url}（GitHub Release，海外用户测速会优先选它）")
        print(f"  4) 清单传 COS  -> {manifest_key}")
        print(f"  清单地址：{manifest_url}")
        return

    token = load_token(args.env_file)
    session = requests.Session()

    print("开始发布（顺序：COS 主地址 → Gitee 备用 → 复验 → 清单）…")
    if use_cos_apk:
        if not os.path.exists(args.cos_script):
            print(f"[错误] 找不到上传工具 {args.cos_script}", file=sys.stderr)
            sys.exit(2)
        cos_upload(args.cos_script, apk_path, cos_apk_key)
        if not args.skip_verify:
            verify_download(cos_apk_url, size, digest)
    release = gitee_create_or_get_release(
        session,
        token,
        args.owner,
        args.repo,
        tag,
        f"辰光时钟 v{version_name} (b{version_code})",
        (info["release_notes"] or {}).get("zh") if isinstance(info["release_notes"], dict) else "",
    )
    gitee_attach_apk(session, token, args.owner, args.repo, release, apk_path, asset_name)

    if args.skip_verify:
        print("  [跳过复验] 你要求跳过的，失败风险自负")
    else:
        verify_download(gitee_url, size, digest)

    if not os.path.exists(args.cos_script):
        print(f"[错误] 找不到上传工具 {args.cos_script}", file=sys.stderr)
        sys.exit(2)

    if args.no_manifest:
        print("  已按 --no-manifest 跳过清单上传：线上用户还不会收到更新提示")
        print(f"\nAPK 已就绪：v{version_name} (b{version_code})")
        print(f"  主地址：{apk_url}")
        print(f"  备用2：{gh_url}")
        return

    cos_upload(args.cos_script, manifest_local, manifest_key)

    # 复核线上清单确实已生效
    r = session.get(f"{manifest_url}?t={int(datetime.now().timestamp())}", timeout=60)
    if r.status_code == 200 and r.json().get("version_code") == version_code:
        print("  线上清单复核通过：version_code 已是 " + str(version_code))
    else:
        print(f"  [警告] 清单复核异常：HTTP {r.status_code} {r.text[:200]}")

    print(f"\n发布完成：v{version_name} (b{version_code})")
    print(f"  主地址：{apk_url}")
    print(f"  备用2：{gh_url}")
    print(f"  更新清单：{manifest_url}")


if __name__ == "__main__":
    main()
