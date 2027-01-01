# Fetch alternatives

Match the URL to a site-specific route before fetching. If it matches, start with that route's first provider. Do not also try the original page or the general-purpose route unless the site-specific route says to.

Use at most two providers per site-specific route, in the listed order. Stop when the chosen provider responds successfully. If it returns an empty or partial result, report the coverage limit; do not try lower-priority providers to fill gaps. Switch to the next provider only for a temporary service failure, such as a timeout, rate limit, or server error. Do not retry in a loop. If no usable content is available, ask for accessible text.

## Reddit threads and comments

Applies to public `reddit.com` post, comment, and `/s/` share links, including links on `www.reddit.com`, `old.reddit.com`, and `np.reddit.com`. Reddit answers most automated clients, including Tor exit IPs, with a 403 block page or a login redirect. Frontends are the reliable route, not reddit.com itself.

1. Helper script, preferred. Run `python3 <skill-directory>/fetch-reddit.py POST_URL`. The script tries redlib frontends in order, solves their proof-of-work challenges, parses the post and every comment, and writes a readable thread file. Read the file named by the `thread=` line on stdout. When the post carries images, the script downloads them and lists their paths under the `IMAGES:` block of the thread file. Read those images through an image-capable route, or run `swift <skill-directory>/ocr-image.swift IMAGE_PATH` when the model cannot read images. Pass `--tor` in Tor mode. The script also tries the archives below as a fallback. Its stderr reports what each provider answered.
2. Manual redlib route. If the helper fails, fetch `https://INSTANCE/r/SUBREDDIT/comments/POST_ID/` from the instances below. The skill owner approved these frontends as the default Reddit provider in January 2027, so they need no per-request approval.
   - A good answer contains the post. It lives in `h1.post_title` and `div.post_body`. Reddit nests each child comment in a `blockquote.replies` block inside its parent `div.comment`. Every comment carries `comment_author`, `comment_score`, and `created` fields.
   - If the answer contains a proof-of-work challenge (`data-challenge` and `data-verify`), solve it. Find the first `i` where `sha256(challenge + ":" + i)` starts with a zero byte. POST that `i` as the body to the verify URL with `Origin`, `Referer`, and `Sec-Fetch-*` headers. Expect HTTP `204`. Then reload the page with the session cookie. Send the verify POST from a runtime that can compute SHA-256, such as Node or Python.
   - Skip instances that answer with a bot challenge you cannot solve: Anubis ("Making sure you"), Gandalf botd, r4fo WASM.
   - Instance status observed January 2027: redlib.ducks.party works after the proof-of-work solve. red.artemislena.eu and redlib.catsarch.com run Anubis. redlib.privacyredirect.com runs Gandalf. reddit.r4fo.com requires a WASM browser challenge. safereddit.com, redlib.tux.pizza, rl.bloat.cat, and redlib.r4fo.com were down or erroring. lr.nadeko.net, troddit.net, reddit.owo.si, and libreddit.bus-hit.me no longer resolve. The instance list is one provider type tried in sequence, not multiple providers.
3. Archives, degraded, last resort. As of January 2027 both OSINT archives fail on recent posts: [Arctic Shift](https://github.com/ArthurHeitmann/arctic_shift/blob/master/api/README.md) answers HTTP 500 "Technical difficulties", and [PullPush](https://pullpush.io/) returns empty results. Try each once with a short timeout. Do not retry in a loop. If an archive answers, read its text fields (`selftext` and `body`).
   - Arctic Shift. Post: `https://arctic-shift.photon-reddit.com/api/posts/ids?ids=POST_ID`. Discussion: `https://arctic-shift.photon-reddit.com/api/comments/tree?link_id=t3_POST_ID&limit=1000&start_depth=20&start_breadth=1000`. For a `/s/` share link, resolve the URL-encoded path with `https://arctic-shift.photon-reddit.com/api/short_links?paths=PATH` first. Read nested `replies.data.children`. The value `kind: more` marks comments omitted from the response.
   - PullPush. Post: `https://api.pullpush.io/reddit/search/submission/?ids=POST_ID`. Discussion: `https://api.pullpush.io/reddit/search/comment/?link_id=POST_ID&size=100`. Use `parent_id` to keep replies in context. A full page may omit further comments.

Fetch comments only when the requested scope includes them. Preserve comment permalinks when citing replies. Name the provider used and say what it covered. Archive results can miss comments or later edits, and counts can be stale. Do not present material marked deleted or removed as currently visible.

### Known dead ends, do not retry

- JSON endpoints on `www.reddit.com`, `old.reddit.com`, `api.reddit.com`, and `np.reddit.com`: 403 block page or a login redirect (`reason=lor2`), also from Tor.
- The `gateway.reddit.com` desktop API: a per-request JS challenge. Solving it returns an app shell, not data.
- Reddit RSS (`.rss`): the backend answers 404 for every resource, including r/AskReddit.
- Search-engine user agents (Googlebot, Bingbot): 403.
- Wayback Machine: often holds no snapshot of a recent thread. Query the CDX API before spending time.
- archive.today: a CAPTCHA wall for scripted clients.
- Jina Reader: passes Reddit's 403 through.

## General-purpose reader for public articles

For a public article on a site with no matching route, fetch the original page first. If that fails to return readable article text, try [Jina Reader](https://jina.ai/reader/) once by prefixing the public article URL with `https://r.jina.ai/`. The reader may return a cached or partial copy. Do not send private, signed, or credential-bearing URLs to it. If it returns no usable text, ask for the article text.
