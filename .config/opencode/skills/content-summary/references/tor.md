# Tor retrieval

Tor mode applies only to the current summary. Use public URLs. If a URL requires login, contains credentials, or is signed, ask for the text instead. Do not use built-in web fetch, search, browser tools, or any direct connection to open the sources.

## Verify Tor

Use the local Tor SOCKS proxy at `127.0.0.1:9050`. Check for a listener with `lsof -nP -iTCP@127.0.0.1:9050 -sTCP:LISTEN`. If none is running, start Tor with `HOMEBREW_NO_AUTO_UPDATE=1 brew services run tor`. This starts it for the current login without enabling it at login. If startup fails, stop and report the error.

Before fetching a source, run this check. Continue only if the request succeeds and the JSON response contains `"IsTor": true`. The check sends no source URLs.

```sh
curl -q --fail --silent --show-error \
  --noproxy '' --proxy socks5h://127.0.0.1:9050 \
  --retry 2 --retry-connrefused --retry-max-time 30 --max-time 20 \
  https://check.torproject.org/api/ip
```

## Retrieve content

- **Video:** Run `python3 <skill-directory>/fetch-transcript.py --tor -- VIDEO_URL`, quoting the URL as one shell argument. If requested, put `--lang LANGUAGE` before `--`. The helper uses Tor for both metadata and captions. If the site refuses the request, explain the error and ask for a transcript.
- **Pages, threads, and feeds:** Fetch the original URL through Tor. Pass the URL as one quoted shell argument, including when it contains query parameters. Use this command with `URL` set to that argument:

  ```sh
  source_file=$(mktemp "${TMPDIR:-/tmp}/content-summary.XXXXXXXX") &&
    if curl -q --fail --silent --show-error --location --max-redirs 8 \
      --globoff --disallow-username-in-url \
      --proto '=http,https' --proto-redir '=http,https' \
      --noproxy '' --proxy socks5h://127.0.0.1:9050 \
      --connect-timeout 15 --max-time 60 --output "$source_file" -- "$URL"; then
      printf '%s\n' "$source_file"
    else
      rm -f -- "$source_file"
      exit 1
    fi
  ```

  Read JSON, XML, and plain text locally. For HTML, use `pandoc --sandbox -f html -t plain "$source_file"` to extract readable text locally. Do not render the page in a browser or load its embedded resources. Remove the downloaded file when finished.
- **Third-party readers:** Try one only if the user approves sending the source URL or post ID to that provider. Use [Fetch alternatives](fetch-alternatives.md) to select a provider and construct its URL, then fetch it through the same Tor route. If no approved route yields readable content, ask the user for the text.
