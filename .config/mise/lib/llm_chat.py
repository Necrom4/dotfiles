# /// script
# dependencies = ["rich>=13,<15"]
# ///

import json
import os
import shlex
import sys
import urllib.request
from contextlib import ExitStack

try:
    import readline
except ImportError:
    pass


def complete(model, messages):
    payload = json.dumps(
        {"model": model, "messages": messages, "stream": True}
    ).encode("utf-8")
    request = urllib.request.Request(
        "http://127.0.0.1:18084/v1/chat/completions",
        data=payload,
        headers={"Content-Type": "application/json"},
    )
    answer = []
    plain = os.environ.get("usage_plain") == "true"
    if not plain:
        from rich.live import Live
        from rich.markdown import Markdown

    with (
        urllib.request.urlopen(request, timeout=1800) as response,
        ExitStack() as display,
    ):
        live = None
        for raw in response:
            line = raw.decode("utf-8").strip()
            if not line.startswith("data:"):
                continue
            data = line[5:].strip()
            if data == "[DONE]":
                break
            chunk = json.loads(data)
            choices = chunk.get("choices", [])
            if choices:
                text = choices[0].get("delta", {}).get("content") or ""
                if text:
                    answer.append(text)
                    if plain:
                        print(text, end="", flush=True)
                    elif live is None:
                        live = display.enter_context(
                            Live(get_renderable=lambda: Markdown("".join(answer)))
                        )
    if plain and (not answer or not answer[-1].endswith("\n")):
        print()
    return "".join(answer)


def main():
    model = os.environ["usage_model"]
    question = os.environ.get("usage_question")
    messages = []
    input_marker = ""
    if (
        sys.stdout.isatty()
        and os.environ.get("TERM") != "dumb"
        and not os.environ.get("NO_COLOR")
    ):
        input_marker = f"\033[38;2;195;232;141m{input_marker}\033[0m"

    while True:
        if question is not None:
            prompt = " ".join(shlex.split(question))
        else:
            try:
                prompt = input(f"{input_marker} ").strip()
            except (EOFError, KeyboardInterrupt):
                print()
                return 0
            if not prompt:
                continue

        messages.append({"role": "user", "content": prompt})
        try:
            answer = complete(model, messages)
        except (OSError, ValueError, KeyError) as error:
            print(f"Error: {error}", file=sys.stderr)
            return 1
        except KeyboardInterrupt:
            print(file=sys.stderr)
            return 130
        if question is not None:
            return 0
        messages.append({"role": "assistant", "content": answer})
        print()


if __name__ == "__main__":
    sys.exit(main())
