---
name: recall-caching-realtime
description: Use when changing list rows, public pages or live updates in the Recall Rails app — fragment cache keys, guest HTTP caching (cache_publicly), cached statistics, Solid Cache, Turbo Stream broadcasts, realtime stream names and Solid Cable — or when a page shows stale or wrong data.
---

# Recall Caching and Realtime

The same row partials are cached, shown on pages and sent by broadcasts, so the two topics belong together. `docs/caching.md` is canonical. For Turbo itself, use the general `turbo` skill.

## The row partials

`cards/_card_row`, `piles/_pile_row`, `categories/_category_row` (cached) and `category_types/_category_type_row`.

A row is shared between users and is also rendered in a background job, without a request. Therefore:

- Never use `current_user`, `can?`, `session`, `params` or `flash` in a row. Pass flags in as locals (`show_actions`, `can_update`).
- Everything the row shows or branches on must be in its `cache [...]` key. The record covers its own columns through `updated_at`. **Counters, `popularity`, `position`, parent slugs, the owner's name and slug, flags, `I18n.locale` and `url_options[:locale]` must be listed**, because they change without touching the record. The last one is there because links carry `?locale=` only for visitors who chose a language in the address.
- Buttons that change data use `action_icon_button` or `action_button` with `method:`. They leave out the CSRF token inside a cached fragment, and Turbo sends the page's token instead. A plain `form_with` or `button_to` could store one user's token for everyone.
- When a row gets a new local, update **all** places that render it: the views, the controller's `turbo_stream` responses, and `realtime_broadcast_locals` or `realtime_broadcast_operations` in the model.

## Guest pages (`cache_publicly`)

Add an action only if the page is the same for every guest. It must not need a session, show a CSRF token, or change data. Search results, redirects and errors stay private automatically. Guest requests skip the session, so anything written to `session` there is lost.

Keep `Vary: Cookie` on these pages. A shared proxy or CDN may cache them,
and that header is all that separates guests from signed-in users.

## Broadcasts

- `RealtimeBroadcastable` sends after commit. Each model lists its streams in `realtime_broadcast_operations(event)`.
- Streams are `[audience, :cards]`, `:piles`, `:categories` or `:category_types`. The audience is `:public`, `:admin` or the owner.
- Only public records may go to `:public`. A record that stops being public must send `:remove` there; `realtime_public_stream_action` decides this.
- Pages subscribe with `realtime_streams(resource)` from `RealtimeStreamsHelper`, never with a hand-written `turbo_stream_from`. Owners follow their own stream, because the public one removes a card when it is unpublished.
- Card streams carry cards from every pile, so each list has its own id: `pile.cards_list_id`.
- `update_all`, `insert_all` and `increment!` send no broadcast.

## Cache stores and cable adapters

| | Cache store | Cable adapter |
|---|---|---|
| Development | Memory; fragments off until `bin/rails dev:cache` | `async` (same process only) |
| Test | Null store | `test` |
| Production | Solid Cache, own SQLite file | Solid Cable, own SQLite file |

A broadcast sent from `bin/rails console` never reaches the browser in development. Use the web console.

## Stale data: where to look

1. The row's cache key lacks something.
2. The write skipped callbacks (see `recall-content`).
3. A statistic is up to 5 minutes old (`ApplicationRecord.expire_statistics_cache`), a feed 5 minutes, the sitemap 1 hour, a guest page in a proxy 60 seconds.

## Tests

`test/integration/caching_test.rb` (shows how to turn caching on in a test), `test/unit/turbo_broadcastable_test.rb`, `test/helpers/realtime_streams_helper_test.rb`, `test/system/{live_updates,public_caching}_test.rb`.
