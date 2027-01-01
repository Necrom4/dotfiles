#!/usr/bin/env python3
"""Fetch a Reddit post and its comments for the content-summary skill.

Reddit answers direct and Tor fetches with 403 block pages or login
redirects, so this helper fetches the thread through redlib-style
frontends. Some frontends answer with a SHA-256 proof-of-work challenge;
the helper solves that challenge and reloads the page. The OSINT
archives (Arctic Shift, PullPush) are a degraded last resort as of
January 2027: Arctic Shift answers HTTP 500 and PullPush returns empty
results for recent posts.

Usage:
    python3 fetch-reddit.py POST_URL [--tor]

Output:
    Metadata lines on stdout (post_id, subreddit, title, author, score,
    created, provider, comments, images, thread). The thread file holds
    the post text, every comment with its depth, author, score, time,
    and body, and the local paths of any post images, which the helper
    downloads. Exit 1 when no provider yields the thread.
"""

import argparse
import hashlib
import html as htmllib
import json
import os
import re
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlsplit

USER_AGENT = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
              "(KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36")

# Redlib-style frontends, in trial order. Status observed January 2027:
# ducks.party works after a proof-of-work solve; the others answer bot
# checks, rate limits, or connection errors. Keep this list current.
INSTANCES = [
    "https://redlib.ducks.party",
    "https://red.artemislena.eu",
    "https://redlib.catsarch.com",
    "https://redlib.privacyredirect.com",
    "https://reddit.r4fo.com",
    "https://safereddit.com",
    "https://redlib.tux.pizza",
    "https://rl.bloat.cat",
]

CONNECT_TIMEOUT = 15
MAX_TIME = 45


def post_id_from(text):
    """Return the base36 post id from a Reddit URL, share link, or bare id."""
    candidate = unquote(text)
    for _ in range(3):
        decoded = unquote(candidate)
        if decoded == candidate:
            break
        candidate = decoded
    match = re.search(r"/comments/([a-z0-9]{5,8})", candidate, re.I)
    if match:
        return match.group(1).lower()
    if re.fullmatch(r"[a-z0-9]{5,8}", candidate.strip(), re.I):
        return candidate.strip().lower()
    raise ValueError(f"Cannot find a post id in: {text}")


def curl_args(jar, tor, out=None, extra=None):
    args = ["curl", "-q", "-sS", "--location", "--max-redirs", "8", "--globoff",
            "--disallow-username-in-url", "--proto", "=http,https",
            "--proto-redir", "=http,https",
            "--connect-timeout", str(CONNECT_TIMEOUT), "--max-time", str(MAX_TIME),
            "-A", USER_AGENT, "-c", jar, "-b", jar]
    if out:
        args += ["-o", out, "-w", "%{http_code}"]
    else:
        args += ["-w", "\n%{http_code}"]
    if tor:
        args += ["--noproxy", "", "--proxy", "socks5h://127.0.0.1:9050"]
    if extra:
        args += extra
    return args


def curl_env(tor):
    if not tor:
        return None
    return {k: v for k, v in os.environ.items()
            if not k.lower().endswith("_proxy")}


def request(url, jar, tor, extra_headers=None, method=None, body=None):
    """Run one curl request. Return (status, body_text)."""
    args = curl_args(jar, tor, extra=extra_headers or [])
    if method == "POST":
        args += ["-X", "POST"]
    if body is not None:
        args += ["-H", "Content-Type: text/plain;charset=UTF-8", "-d", body]
    result = subprocess.run(args + ["--", url], text=True, capture_output=True,
                            env=curl_env(tor))
    if result.returncode:
        raise RuntimeError(result.stderr.strip().splitlines()[-1] or "curl failed")
    text = result.stdout
    # -w wrote the status after the body, separated by a newline.
    parts = text.rsplit("\n", 1)
    if len(parts) == 2 and parts[1].strip().isdigit():
        return int(parts[1].strip()), parts[0]
    return 0, text

def classify(body):
    """Describe what an instance answered: content, PoW, bot check, or error."""
    if 'class="post_title"' in body:
        return "content"
    if "data-challenge=" in body and "data-verify" in body:
        return "pow"
    if "Making sure you" in body:
        return "anubis"
    if "gandalf" in body.lower():
        return "botd"
    if "Checking you are not a bot" in body:
        return "r4fo"
    return "unknown"


def solve_pow(base, page_url, body, jar, tor):
    """Solve the SHA-256 leading-zero-byte challenge. Return True on 204."""
    challenge = re.search(r'data-challenge="([^"]+)"', body).group(1)
    verify = base + re.search(r'data-verify="([^"]+)"', body).group(1)
    headers = ["-H", f"Origin: {base}", "-H", f"Referer: {page_url}",
               "-H", "Sec-Fetch-Mode: cors", "-H", "Sec-Fetch-Site: same-origin",
               "-H", "Sec-Fetch-Dest: empty"]
    for i in range(100000):
        digest = hashlib.sha256(f"{challenge}:{i}".encode()).digest()
        if digest[0] != 0:
            continue
        status, _ = request(verify, jar, tor, extra_headers=headers,
                            method="POST", body=str(i))
        return status == 204
    return False


def strip_tags(text):
    text = re.sub(r"<br\s*/?>", "\n", text)
    text = re.sub(r"</p>", "\n", text)
    text = re.sub(r"<[^>]+>", "", text)
    return re.sub(r"\n{3,}", "\n\n", htmllib.unescape(text)).strip()


def find_post_images(body):
    """Return srcs for post images on a redlib page, capped at ten.

    Redlib proxies post media under /img/; avatars live under
    /img/snoovatar/ and link previews under /preview/, so both are
    skipped. The post region ends at the first comment block.
    """
    start = body.find('class="post')
    match = re.search(r'<div id="[a-z0-9]+" class="comment', body)
    end = match.start() if match else len(body)
    if start < 0 or end <= start:
        return []
    srcs = []
    for tag in re.finditer(r"<img[^>]*>", body[start:end]):
        src = re.search(r'src="([^"]+)"', tag.group(0))
        if not src:
            continue
        src = htmllib.unescape(src.group(1))
        if src.startswith("/img/") and "snoovatar" not in src:
            srcs.append(src)
        elif "redd.it" in src:
            srcs.append(src)
    return srcs[:10]


def parse_post(body):
    """Extract the post from a redlib thread page."""
    post = {}
    match = re.search(r'class="post_subreddit" href="/r/([^"]+)"', body)
    post["subreddit"] = match.group(1) if match else ""
    match = re.search(r'class="post_author[^"]*" href="/user/([^"]+)"', body)
    post["author"] = match.group(1) if match else ""
    match = re.search(r'class="created" title="([^"]*)"', body)
    post["created"] = match.group(1) if match else ""
    match = re.search(r'<h1 class="post_title">(.*?)</h1>', body, re.S)
    if match:
        title_html = re.sub(r"<a\b.*?</a>", "", match.group(1), flags=re.S)
        post["title"] = strip_tags(title_html)
        flair = re.search(r'class="post_flair"[^>]*><span>([^<]*)</span>',
                          match.group(1))
        post["flair"] = flair.group(1) if flair else ""
    else:
        post["title"], post["flair"] = "", ""
    match = re.search(r'<div class="post_body">\s*<div class="md">(.*?)</div>\s*</div>',
                      body, re.S)
    post["body"] = strip_tags(match.group(1)) if match else ""
    match = re.search(r'<div class="post_score" title="(\d+)">', body)
    post["score"] = int(match.group(1)) if match else None
    post["images"] = find_post_images(body)
    return post


def parse_comments(body):
    """Walk nested comment blocks and return one dict per comment."""
    tokens = []
    for m in re.finditer(r'<div id="([a-z0-9]+)" class="comment[^"]*"', body):
        tokens.append((m.start(), "open", m.group(1)))
    for m in re.finditer(r"</details>", body):
        tokens.append((m.start(), "close", None))
    tokens.sort()
    stack, marks = [], {}
    for pos, kind, val in tokens:
        if kind == "open":
            stack.append([val, pos])
            marks[val] = [len(stack), pos, None]
        elif stack:
            opened = stack.pop()
            marks[opened[0]][2] = pos
    comments = []
    ordered = sorted(marks.items(), key=lambda kv: kv[1][1])
    for cid, (depth, start, end) in ordered:
        segment = body[start:end if end else len(body)]
        score = re.search(r'<p class="comment_score" title="(\d+)">', segment)
        author = re.search(r'<a class="comment_author\s*(op)?\s*" href="/user/([^"]+)">',
                           segment)
        created = re.search(r'class="created" title="([^"]*)"', segment)
        text = re.search(r'<div class="comment_body[^"]*"><div class="md">(.*?)</div></div>',
                         segment, re.S)
        comments.append({
            "id": cid,
            "depth": depth,
            "score": int(score.group(1)) if score else None,
            "author": author.group(2) if author else "?",
            "op": bool(author and author.group(1)),
            "created": created.group(1) if created else "",
            "body": strip_tags(text.group(1)) if text else "(no body found)",
        })
    return comments


def download(url, jar, tor, out):
    """Fetch url into the file out. Return the HTTP status code."""
    result = subprocess.run(curl_args(jar, tor, out=out) + ["--", url],
                            capture_output=True, text=True, env=curl_env(tor))
    if result.returncode:
        raise RuntimeError(result.stderr.strip().splitlines()[-1] or "curl failed")
    code = result.stdout.strip()
    return int(code) if code.isdigit() else 0


def save_images(base, post, jar, tor):
    """Download each post image next to the thread data. Return the paths."""
    paths = []
    for src in post.get("images", []):
        url = src if src.startswith("http") else base + src
        suffix = os.path.splitext(urlsplit(url).path)[1] or ".png"
        out = tempfile.mktemp(prefix="content-summary-reddit-img-", suffix=suffix)
        try:
            if download(url, jar, tor, out) == 200:
                paths.append(out)
            else:
                os.remove(out)
        except (RuntimeError, OSError):
            pass
    return paths


def fetch_thread(post_id, tor, subreddit="x"):
    """Try each redlib instance. Return (provider, post, comments) or raise."""
    errors = []
    for base in INSTANCES:
        jar = tempfile.mktemp(prefix="fetch-reddit-")
        try:
            url = f"{base}/r/{subreddit}/comments/{post_id}/"
            status, body = request(url, jar, tor)
            kind = classify(body) if status == 200 else f"HTTP {status}"
            if kind == "pow":
                if not solve_pow(base, url, body, jar, tor):
                    errors.append(f"{base}: proof-of-work solve failed")
                    continue
                status, body = request(url, jar, tor)
                kind = classify(body) if status == 200 else f"HTTP {status}"
            if kind != "content" or 'class="post_title"' not in body:
                errors.append(f"{base}: {kind}")
                continue
            post = parse_post(body)
            if not post.get("title"):
                errors.append(f"{base}: no post title in response")
                continue
            comments = parse_comments(body)
            post["images"] = save_images(base, post, jar, tor)
            print(f"fetch-reddit: {base} answered ({len(comments)} comments)",
                  file=sys.stderr)
            return base, post, comments
        except RuntimeError as error:
            errors.append(f"{base}: {error}")
        finally:
            for suffix in ("", ".txt"):
                try:
                    os.remove(jar + suffix)
                except OSError:
                    pass
    raise RuntimeError("No instance yielded the thread. Attempts:\n  "
                       + "\n  ".join(errors))


def fetch_archives(post_id, tor):
    """Last resort: Arctic Shift and PullPush. Return (provider, text)."""
    endpoints = [
        ("arctic-shift", [
            f"https://arctic-shift.photon-reddit.com/api/posts/ids?ids={post_id}",
            f"https://arctic-shift.photon-reddit.com/api/comments/tree?link_id=t3_{post_id}&limit=1000&start_depth=20&start_breadth=1000",
        ]),
        ("pullpush", [
            f"https://api.pullpush.io/reddit/search/submission/?ids={post_id}",
            f"https://api.pullpush.io/reddit/search/comment/?link_id={post_id}&size=100",
        ]),
    ]
    for name, urls in endpoints:
        chunks = []
        for url in urls:
            try:
                status, body = request(url, tempfile.mktemp(prefix="fetch-reddit-"), tor)
                if status == 200 and body.strip():
                    chunks.append(body)
            except RuntimeError:
                pass
        if chunks:
            print(f"fetch-reddit: archives answered via {name}", file=sys.stderr)
            return name, "\n\n".join(chunks)
    return None, None


def render_thread(provider, post, comments):
    lines = ["=== POST ==="]
    lines.append(f"SUBREDDIT: r/{post.get('subreddit', '')}")
    lines.append(f"TITLE: {post.get('title', '')}")
    if post.get("flair"):
        lines.append(f"FLAIR: {post['flair']}")
    lines.append(f"AUTHOR: u/{post.get('author', '')}")
    if post.get("score") is not None:
        lines.append(f"SCORE: {post['score']}")
    if post.get("created"):
        lines.append(f"CREATED: {post['created']}")
    lines.append(f"PROVIDER: {provider}")
    lines.append("BODY:")
    lines.append(post.get("body", ""))
    if post.get("images"):
        lines.append("")
        lines.append(f"IMAGES ({len(post['images'])}):")
        lines.extend(post["images"])
    lines.append("")
    lines.append(f"=== COMMENTS ({len(comments)}) ===")
    for comment in comments:
        op = " (OP)" if comment["op"] else ""
        score = comment["score"] if comment["score"] is not None else "?"
        lines.append(f"--- depth={comment['depth']} id={comment['id']} "
                     f"u/{comment['author']}{op} score={score} "
                     f"[{comment['created']}]")
        lines.append(comment["body"])
        lines.append("")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tor", action="store_true",
                        help="Use the local Tor SOCKS proxy")
    parser.add_argument("url", help="Reddit post URL or post id")
    args = parser.parse_args()

    try:
        post_id = post_id_from(args.url)
        match = re.search(r"/r/([^/]+)/comments/", unquote(args.url))
        subreddit = match.group(1) if match else "x"
        try:
            provider, post, comments = fetch_thread(post_id, args.tor, subreddit)
            content = render_thread(provider, post, comments)
            comment_count = len(comments)
        except RuntimeError as redlib_error:
            provider, raw = fetch_archives(post_id, args.tor)
            if provider is None:
                raise RuntimeError(f"{redlib_error}\nArchives also failed.")
            post, comments = {"title": "(see raw archive JSON)"}, []
            content = (f"=== POST (raw {provider} JSON) ===\n{raw}\n")
            comment_count = None
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8",
                                         prefix="content-summary-reddit-",
                                         suffix=".txt", delete=False) as output:
            output.write(content + "\n")
            thread_path = output.name
        print(f"post_id={post_id}")
        if comments or post.get("subreddit"):
            print(f"subreddit={post.get('subreddit', '')}")
            print(f"title={post.get('title', '')}")
            print(f"author={post.get('author', '')}")
            if post.get("score") is not None:
                print(f"score={post['score']}")
            if post.get("created"):
                print(f"created={post['created']}")
        print(f"provider={provider}")
        if comment_count is not None:
            print(f"comments={comment_count}")
        if post.get("images"):
            print(f"images={len(post['images'])}")
        print(f"thread={thread_path}")
    except (RuntimeError, OSError, ValueError) as error:
        print(f"fetch-reddit: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
