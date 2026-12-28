# Caching

Follows the [Rails caching guide](https://guides.rubyonrails.org/caching_with_rails.html). Three layers, each
with its own rule for staying correct.

| Layer | Where | Lives in | Expires |
|---|---|---|---|
| HTTP caching | `PublicCaching` | proxy or CDN | 60 s (feeds 5 min) |
| Fragment caching | the list rows: `cards/_card_row`, `piles/_pile_row`, `categories/_category_row` | Rails cache store | when the key changes |
| Low-level caching | `StatisticsConcern#cached_statistics` (home page, statistics page) | Rails cache store | 5 min |

The cache store is Solid Cache in production (its own SQLite file, `storage/recall_production_cache.sqlite3`),
a memory store in development and a null store in tests.

## HTTP caching for visitors

`cache_publicly only: %i[index show]` is on the category, pile and card pages and the info pages. For a request
with **no session cookie, no signed-in user and no search term** it:

- skips the session, so there is no `Set-Cookie`;
- leaves out the CSRF meta tag (a guest page has no form that needs it);
- sends `Cache-Control: max-age=0, public, s-maxage=60` and `X-Accel-Expires: 60`. The browser must ask again,
  otherwise a visitor who signs in would be shown the signed-out page from the browser's own cache. Only a shared
  cache keeps the page, for 60 seconds. Feeds use `cache_publicly ttl: 5.minutes`;
- adds `Cookie` to `Vary`, so a shared cache never answers a request that has a cookie with the guest's copy.

Anything else stays `private`: signed-in users, requests that carry the session cookie, search results, and any
response that is not a success. A guest who asks for an unpublished pile is redirected with a flash message and
without shared caching (`stop_visitor_caching` brings the session back). Sign-in, sign-up and everything that
changes data are never marked public.

The same idea is used in gundestrup.net (`docs/CACHING.md` there). `/sitemap.xml` sends its own `public` headers
and can share the same cache. Its addresses never carry `?locale=`, since one copy serves everyone.

`stale_when_importmap_changes` in `ApplicationController` makes any ETag include the importmap, so a changed
JavaScript pin invalidates cached HTML.

## The proxy (shared cache)

**Status:** the app side is built and tested (`test/integration/caching_test.rb`, and the browser test
`test/system/public_caching_test.rb`, which signs in from a cached page with the token checks on). The proxy
settings below are a recipe. They have **not been tried against a running recall site**.

Without a proxy nothing is kept: Puma itself does not cache responses. A reverse
proxy or CDN that does must follow `Vary`, so the pages it keeps are safe
because of `Vary: Cookie`. Never remove that header.

Rules for any proxy:

- Cache only requests **without** the session cookie `_recall_session` and without `remember_user_token`
  (someone who chose "remember me" may have no session cookie yet). Those requests go to the app.
- Never cache sign-in (`/users`), `/admin`, search (`?search=`), or anything that is not `GET` or `HEAD`.
- Never turn off the proxy's `Set-Cookie` check (for example `proxy_ignore_headers Set-Cookie`) on its own: a
  forced cache would hand the first visitor's session cookie and token to the next visitor. The app sends no
  `Set-Cookie` on the pages it marks public, so there is no need.
- Visitors see a changed page within a minute. Signed-in users always reach the app and see their own changes at
  once.

### nginx

```nginx
proxy_cache_path /var/cache/nginx/recall levels=1:2 keys_zone=recall:10m
                 max_size=200m inactive=10m use_temp_path=off;

server {
  # ...TLS, http2 and http3 as usual...

  location / {
    proxy_pass http://127.0.0.1:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;

    proxy_cache recall;
    proxy_cache_methods GET HEAD;
    proxy_cache_key "$scheme$host$request_uri";
    proxy_cache_bypass $cookie__recall_session $cookie_remember_user_token $arg_search;
    proxy_no_cache     $cookie__recall_session $cookie_remember_user_token $arg_search;
    proxy_cache_lock on;
    proxy_cache_use_stale error timeout updating http_500 http_502 http_503;
    proxy_cache_background_update on;
    add_header X-Cache-Status $upstream_cache_status always;
  }

  # Never cache sign-in or administration.
  location ~ ^/(users|admin)(/|$) {
    proxy_pass http://127.0.0.1:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
  }
}
```

nginx takes the 60 seconds from `X-Accel-Expires`, and does not store a response that has `Set-Cookie` or is
`private`, so a page the app did not mark public is never stored. Check the syntax with `nginx -t` before
reloading.

### Caddy

Caddy has no built-in cache. Build it with a cache module such as Souin
(`github.com/darkweak/souin/plugins/caddy`), set a default TTL of one minute, and skip requests that carry the
`_recall_session` or `remember_user_token` cookie, or a `search` query. The app sends `s-maxage=60`, which Souin
follows. Check the module's documentation for the exact settings.

### Cloudflare (free plan)

Cloudflare does not cache HTML unless a Cache Rule says so, and it ignores `X-Accel-Expires`. It does follow
`s-maxage`, and it never stores a response with `Set-Cookie`. Make two Cache Rules, in this order:

1. **Bypass cache** when the request has a session or remember-me cookie, has a `search` query, or the path starts
   with `/admin` or `/users`: for example `http.cookie contains "_recall_session"` or
   `http.cookie contains "remember_user_token"`.
2. **Eligible for cache** for `GET` of `/`, `/categories` (this includes the piles and cards nested under it) and `/info`, with Edge TTL set to use
   the origin's `Cache-Control`.

Check two things before trusting it:

- **Minimum edge time.** Cloudflare's documentation lists a minimum Edge TTL on the free plan that may be longer
  than 60 seconds. If it applies, an edited page stays old at the edge for that long and you must purge after
  edits.
- **Language.** The page language comes from `?locale=` first, then the signed-in user's saved choice, then
  `Accept-Language` (`LocaleSwitching` concern). A guest page can therefore differ between two requests for the
  same path. Responses chosen by `Accept-Language` carry `Vary: Accept-Language`, but Cloudflare ignores `Vary`, so
  either add the normalised `Accept-Language` (`da` or not) to the Cache Key, or bypass the cache for requests
  that send `Accept-Language` without `?locale=`. Include the query string `locale` in the Cache Key either way.
  Fragment caches already include `I18n.locale`.
- **`Vary`.** Cloudflare ignores `Vary` unless a rule says otherwise. If a Turbo or `fetch` request for a cached
  address is answered with the full cached page, put such requests in the bypass rule.

### Check that it works

```bash
curl -sI https://example.org/categories | grep -iE "cache-control|set-cookie|x-cache-status"
```

Run it twice. The first answer has `X-Cache-Status: MISS` and the second `HIT`, and neither has `Set-Cookie`. The
`Cache-Control` is `max-age=0, public, s-maxage=60`. Then repeat with `-H "Cookie: _recall_session=x"`: you should
see `BYPASS` and a `private` cache-control. With Cloudflare, read `cf-cache-status` instead (`MISS`, then `HIT`).

### Content-Security-Policy

recall sends its policy (`config/initializers/content_security_policy.rb`) in report-only mode: browsers report
what it would block, but block nothing. The two inline importmap scripts are allowed by hash. Do not switch to a
per-session nonce: a page cached for visitors has no session, so it cannot carry one. The header is cached with its
page, so a changed policy reaches guests when the cached copy expires.

## Fragment caching

Each list row is wrapped in `cache [...]`. The key is the record (its `cache_key_with_version`, so `updated_at`)
plus everything else the row shows or branches on:

- **counters** (`cards_count`, `piles_count`, `popularity`): `counter_culture` and `increment!` change them
  without touching `updated_at`, so they are in the key. A `touch: true` chain would show stale counts;
  `card.position` is also in the key because the row shows it and sorting can change it;
- **slugs** of parents and owners used in links, and the owner's display name;
- **the flags that change the buttons** (`show_actions`, `can_update`), `I18n.locale`, and `url_options[:locale]`:
  links carry `?locale=` only for a visitor who chose a language in the address.

A row holds no CSRF token, because the copy is shared between users. Turbo sends the token of the page.

The rows are also rendered by the realtime broadcasts, and cache keys built from the same locals make the cached
and broadcast copies identical. Template changes expire fragments by themselves (the template digest is part of
the key). Old entries are removed by the store's size and age limits (`config/cache.yml`).

Not cached on purpose: pages for signed-in users as a whole (flash messages and per-user buttons make
conditional GET unsafe), and the learn page (it counts a use on every visit). Turbo fetches a link when the pointer
rests on it, so links to the learn page and the language links have `data-turbo-prefetch="false"`.

## Low-level caching

`ApplicationRecord.frontpage_statistics` and `.detailed_statistics` store plain arrays under
`statistics/frontpage` and `statistics/detailed` for 5 minutes, with `race_condition_ttl` so one request
rebuilds while others serve the old value. The categories and piles that the pages link to are cached with the
records, so both pages run no queries until the statistics expire. `ApplicationRecord.expire_statistics_cache` drops both, for example
after a big import.

## Development and tests

- Development shows fresh data by default. `bin/rails dev:cache` switches fragment caching and the cached
  statistics on and off (it creates `tmp/caching-dev.txt`).
- The test suite uses a null store. `test/integration/caching_test.rb` swaps in a memory store, turns caching
  and forgery protection on, and restores them afterwards. `test/integration/query_count_test.rb` checks that lists
  and exports run no extra queries per row.
- Check a running server: `curl -sI https://example.org/categories | grep -iE "cache-control|set-cookie"` shows
  `public, s-maxage=60` and no cookie for a guest.

## Related documentation

- [Statistics](statistics.md) — the cached statistics
- [Database](database.md) — the Solid Cache file
- [Environment Configuration](configuration.md)

---

[Documentation Index](README.md)
