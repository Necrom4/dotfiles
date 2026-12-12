# Fetch alternatives

Match the URL to a site-specific route before fetching. If it matches, start with that route's first provider. Do not also try the original page or the general-purpose route unless the site-specific route says to.

Use at most two providers per site-specific route, in the listed order. Stop when the chosen provider responds successfully. If it returns an empty or partial result, report the coverage limit; do not try lower-priority providers to fill gaps. Switch to the next provider only for a temporary service failure, such as a timeout, rate limit, or server error. Do not retry in a loop. If no usable content is available, ask for accessible text.

## Reddit threads and comments

Applies to public `reddit.com` post, comment, and `/s/` share links, including links on `www.reddit.com` and `old.reddit.com`. Start with Arctic Shift because direct automated Reddit fetches can return a block page.

1. [Arctic Shift](https://github.com/ArthurHeitmann/arctic_shift/blob/master/api/README.md). Extract `POST_ID` from the segment after `/comments/`. For a `/s/` share link, resolve the URL-encoded path with `https://arctic-shift.photon-reddit.com/api/short_links?paths=PATH` first.
   - Post: `https://arctic-shift.photon-reddit.com/api/posts/ids?ids=POST_ID`
   - Discussion: `https://arctic-shift.photon-reddit.com/api/comments/tree?link_id=t3_POST_ID&limit=1000&start_depth=20&start_breadth=1000`
   - For a specific comment, focus on that comment and its replies. Read nested `replies.data.children`; `kind: more` marks comments omitted from the response.
2. [PullPush](https://pullpush.io/), only if Arctic Shift is temporarily unavailable. Use it for the failed lookup if the post ID is known.
   - Post: `https://api.pullpush.io/reddit/search/submission/?ids=POST_ID`
   - Discussion: `https://api.pullpush.io/reddit/search/comment/?link_id=POST_ID&size=100`
   - Use `parent_id` to keep replies in context. A full page may omit further comments.

Fetch comments only when the requested scope includes them. Use the text fields (`selftext` and `body`) and preserve comment permalinks when citing replies. Name the archive and say what it covered. Archive results can miss comments or later edits, and counts can be stale. Do not present material marked deleted or removed as currently visible.

## General-purpose reader for public articles

For a public article on a site with no matching route, fetch the original page first. If that fails to return readable article text, try [Jina Reader](https://jina.ai/reader/) once by prefixing the public article URL with `https://r.jina.ai/`. The reader may return a cached or partial copy. Do not send private, signed, or credential-bearing URLs to it. If it returns no usable text, ask for the article text.
