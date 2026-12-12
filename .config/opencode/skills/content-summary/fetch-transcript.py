#!/usr/bin/env python3
"""Fetch captions as timestamped text for the content-summary skill.

Inspired by pedropombeiro/dotfiles .agents/skills/video-takeaways.
"""

import argparse
import html
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit


def run(args, env):
    result = subprocess.run(args, text=True, capture_output=True, env=env)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "yt-dlp failed")
    return result.stdout


def select_track(info, requested):
    manual = info.get("subtitles") or {}
    automatic = info.get("automatic_captions") or {}

    def match(tracks, language):
        if not language:
            return None
        base = language.split("-")[0]
        candidates = [language] if language.endswith("-orig") else [
            language + "-orig", base + "-orig", language, base
        ]
        candidates += [] if language.endswith("-orig") else [
            key for key in sorted(tracks) if key.startswith(base + "-")
        ]
        return next((key for key in candidates if key in tracks), None)

    for language in ([requested] if requested else [info.get("language"), "en"]):
        for source, tracks in (("manual", manual), ("automatic", automatic)):
            found = match(tracks, language)
            if found:
                return source, found
    if not requested:
        for source, tracks in (("manual", manual), ("automatic", automatic)):
            if tracks:
                return source, sorted(tracks)[0]
    available = ", ".join(sorted(set(manual) | set(automatic))) or "none"
    raise RuntimeError(f"No matching captions. Available languages: {available}")


def normalize(path, automatic):
    lines = []
    seconds = None
    previous = ""
    for raw in path.read_text(encoding="utf-8-sig").splitlines():
        cue = re.match(r"^(?:(\d+):)?(\d{2}):(\d{2})\.\d+\s+-->", raw)
        if cue:
            seconds = int(cue.group(1) or 0) * 3600 + int(cue.group(2)) * 60 + int(cue.group(3))
            continue
        if seconds is None or not raw.strip() or raw.startswith(("WEBVTT", "Kind:", "Language:")):
            continue
        text = html.unescape(re.sub(r"<[^>]*>", "", raw)).strip()
        text = re.sub(r"\s+", " ", text)
        if not text or text == previous:
            continue
        output = text
        if automatic and previous:
            if text.lower() in previous.lower():
                continue
            old, new = previous.split(), text.split()
            for n in range(min(len(old), len(new)), 0, -1):
                if [x.lower() for x in old[-n:]] == [x.lower() for x in new[:n]]:
                    output = " ".join(new[n:])
                    break
        previous = text
        if output:
            hours, rest = divmod(seconds, 3600)
            minutes, sec = divmod(rest, 60)
            lines.append(f"{seconds}\t{hours:02}:{minutes:02}:{sec:02}\t{output}")
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", help="Preferred caption language")
    parser.add_argument("--tor", action="store_true", help="Use the local Tor SOCKS proxy")
    parser.add_argument("url", help="Video URL")
    args = parser.parse_args()

    downloader = ["yt-dlp"]
    env = None
    if args.tor:
        downloader += [
            "--ignore-config", "--no-plugin-dirs", "--no-cache-dir",
            "--no-remote-components", "--downloader", "native",
            "--proxy", "socks5h://127.0.0.1:9050",
            "--socket-timeout", "30", "--retries", "0", "--extractor-retries", "0",
        ]
        env = {key: value for key, value in os.environ.items() if not key.lower().endswith("_proxy")}

    try:
        with tempfile.TemporaryDirectory(prefix="video-summary-") as directory:
            if args.tor:
                url = urlsplit(args.url)
                if url.scheme not in ("http", "https") or not url.hostname or url.username is not None:
                    raise ValueError("Tor mode requires a public HTTP(S) URL without credentials.")
                # Some subtitle formats fall back to FFmpeg, which cannot use a SOCKS proxy.
                downloader += ["--ffmpeg-location", directory]
            info = json.loads(run(
                [*downloader, "--dump-single-json", "--skip-download", "--no-playlist", "--", args.url],
                env,
            ))
            source, language = select_track(info, args.lang)
            flag = "--write-subs" if source == "manual" else "--write-auto-subs"
            run(
                [*downloader, "--skip-download", "--no-playlist", flag, "--sub-langs", language,
                 "--sub-format", "vtt", "-o", str(Path(directory) / "source.%(ext)s"), "--", args.url],
                env,
            )
            files = list(Path(directory).glob("source*.vtt"))
            if not files:
                raise RuntimeError("The selected caption track did not produce a VTT file.")
            lines = normalize(files[0], source == "automatic")
        if not lines:
            raise RuntimeError("Caption normalization produced an empty transcript.")
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", prefix="video-summary-transcript-",
                                         suffix=".tsv", delete=False) as output:
            output.write("\n".join(lines) + "\n")
        thumbnails = [item for item in (info.get("thumbnails") or []) if item.get("url")]
        thumbnail = max(thumbnails, key=lambda item: (item.get("width") or 0) * (item.get("height") or 0), default={})
        for key, value in (
            ("title", info.get("title")), ("uploader", info.get("uploader") or info.get("channel")),
            ("duration_seconds", info.get("duration")), ("video_id", info.get("id")),
            ("webpage_url", info.get("webpage_url") or args.url), ("caption_language", language),
            ("caption_source", source), ("thumbnail_url", thumbnail.get("url")), ("transcript", output.name),
        ):
            if value is not None:
                print(f"{key}={value}")
    except (RuntimeError, OSError, ValueError) as error:
        print(f"fetch-transcript: {error}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
