<!-- Generated from docs/templates/README.statistics.md.erb. Edit the template, then run `make update-readmes`. -->

# Statistics Management Documentation

The application centralizes statistics in the **StatisticsConcern** (`app/models/concerns/statistics_concern.rb`).

## 🎯 Overview

`StatisticsConcern` provides model-level statistics methods used by the public pages and the admin dashboard. Public statistics are restricted to what a guest may read (`accessible_by(Ability.new(nil))`), and the detailed and frontpage results are cached for 5 minutes.

## 📋 Available Statistics Methods

### Basic Statistics (admin, uncached)

```ruby
ApplicationRecord.basic_statistics
# => { total_categories:, total_piles:, total_cards:, total_users: }
```

Counts everything, including drafts. Use for admin views.

### Detailed Statistics (cached 5 minutes)

```ruby
ApplicationRecord.detailed_statistics
# => { total_categories:, total_piles:, total_cards:, total_users:,
#      popular_piles:, recent_piles:, recent_cards:, updated_cards:,
#      top_card_creators:, top_pile_creators: }
```

Only counts publicly visible categories, piles and cards; `total_users` counts the accounts with a confirmed email address. Use `ApplicationRecord.uncached_detailed_statistics` to bypass the cache.

### Frontpage Statistics (cached 5 minutes)

```ruby
ApplicationRecord.frontpage_statistics
# => { popular_piles: ..., recent_piles: ... }
```

## 🏗️ Caching

- `detailed_statistics` and `frontpage_statistics` use `Rails.cache.fetch("statistics/<name>", expires_in: 5.minutes, race_condition_ttl: 10.seconds)`.
- `StatisticsConcern::STATISTICS_TTL` is `5.minutes`.
- Caching only happens when `ActionController::Base.perform_caching` is enabled; otherwise results are calculated directly.
- Relations are loaded to arrays before caching so cached values do not re-run queries on read.
- `ApplicationRecord.expire_statistics_cache` deletes `statistics/frontpage` and `statistics/detailed` (for example after an import or from the console).
- In development caching is off unless `tmp/caching-dev.txt` exists (`bin/rails dev:cache`); tests use a null store.

Popularity counters change without touching `updated_at`, so a short TTL is simpler and safer than a version key.

## 📊 Controller Integration

`InfoController` uses the concern:

```ruby
class InfoController < ApplicationController
  cache_publicly only: %i[index getting_started learning about history license statistics]

  def index
    stats = ApplicationRecord.frontpage_statistics
    @popular_piles = stats[:popular_piles]
    @latest_piles = stats[:recent_piles]
  end

  def statistics
    stats = ApplicationRecord.detailed_statistics
    @total_categories = stats[:total_categories]
    @total_piles = stats[:total_piles]
    @total_cards = stats[:total_cards]
    @total_users = stats[:total_users]
    @popular_piles = stats[:popular_piles]
    @latest_piles = stats[:recent_piles]
    @latest_cards = stats[:recent_cards]
    @updated_cards = stats[:updated_cards]
    @top_card_creators = stats[:top_card_creators]
    @top_pile_creators = stats[:top_pile_creators]
  end
end
```

The admin dashboard uses `ApplicationRecord.basic_statistics` and `detailed_statistics` together with Solid Queue and connection-pool statistics.

## 🔧 Model Scopes Used

```ruby
# Pile scopes
Pile.popular(limit)
Pile.recent(limit)

# Card scopes
Card.recent(limit)
Card.recently_updated(limit)

# Category scopes
Category.most_active

# User scopes
User.top_card_creators(limit)
User.top_pile_creators(limit)
```

## 🧪 Testing

```ruby
class StatisticsConcernTest < ActiveSupport::TestCase
  test "detailed statistics only count public content" do
    stats = ApplicationRecord.uncached_detailed_statistics
    assert_equal Pile.accessible_by(Ability.new(nil)).count, stats[:total_piles]
  end
end
```

The concern is covered by unit, controller and integration tests. Clear the cache in tests that change data when `perform_caching` is on (`ApplicationRecord.expire_statistics_cache`).

## 🔄 Maintenance

```bash
# Clear cached statistics
bin/rails runner "ApplicationRecord.expire_statistics_cache"

# Inspect counts
bin/rails runner "pp ApplicationRecord.basic_statistics"

# Inspect connection pool and SQLite file size
bin/rails runner "pp ActiveRecord::Base.connection_pool.stat"
bin/rails runner "puts File.size('storage/recall_development.sqlite3')"
```

## 🔄 Background Jobs Statistics

```bash
# Check Solid Queue status
curl http://localhost:3000/health

# Monitor job processing
bin/rails runner "puts SolidQueue::Job.count"
bin/rails runner "puts SolidQueue::FailedExecution.count"
bin/rails runner "puts SolidQueue::Process.count"
```

Job quality guidance (idempotency, retries, timeouts) is in [Code Quality & Security](quality.md#-background-jobs-quality).

## 📚 Related Documentation

- **[Main README](../README.md)** — application overview
- **[Testing Documentation](tests.md)** — test coverage and strategy
- **[Code Quality & Security](quality.md)** — quality tools and standards
- **[Caching](caching.md)** — HTTP, fragment and low-level caching rules

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 08:42 AM UTC*
