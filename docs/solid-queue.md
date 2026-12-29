<!-- Generated from docs/templates/README.solid_queue.md.erb. Edit the template, then run `make update-readmes`. -->

# Solid Queue Centralized Configuration

This document describes the Solid Queue 1.7.2 configuration used by the application. Runtime settings are read from environment variables by `config/initializers/solid_queue.rb`; process definitions are stored in `config/queue.yml`, recurring tasks in `config/recurring.yml`, and the queue schema in `db/queue_schema.rb`.

## 🎯 Configuration Philosophy

- **Checked-in defaults** in `config/queue.yml`, `config/recurring.yml` and `config/initializers/solid_queue.rb`
- **Environment-specific overrides** through the variables documented below
- **Separate SQLite queue database** in development and production (`config/database.yml`)
- **Single-server default**: in production the Solid Queue supervisor runs inside Puma (`SOLID_QUEUE_IN_PUMA=true`)

## 📁 Configuration Files

### 1. `config/queue.yml`

```yaml
default: &default
  dispatchers:
    - polling_interval: 1
      batch_size: 500
  workers:
    - queues: "*"
      threads: 3
      processes: <%= ENV.fetch("JOB_CONCURRENCY", 1) %>
      polling_interval: 0.1

development:
  <<: *default

test:
  <<: *default

production:
  <<: *default
```

`JOB_CONCURRENCY` sets the number of worker processes; each process uses 3 threads.

### 2. `config/recurring.yml`

```yaml
production:
  clear_solid_queue_finished_jobs:
    command: "SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)"
    schedule: every hour at minute 12
  delete_unconfirmed_accounts:
    command: "User.delete_unconfirmed"
    schedule: every day at 3:30am
  update_query_statistics:
    command: "ActiveRecord::Base.with_connection { |connection| connection.execute('PRAGMA optimize=0x10002') }"
    schedule: every day at 4am
```

`update_query_statistics` gives SQLite the table statistics it uses to choose indexes.

Jobs queued inside a transaction are saved to the queue when it commits, and dropped if it rolls back (`enqueue_after_transaction_commit` in `ApplicationJob`).

### 3. `config/initializers/solid_queue.rb`

Reads:

- `SOLID_QUEUE_SILENCE_POLLING` — default `true` in production, `false` otherwise
- `SOLID_QUEUE_PRESERVE_FINISHED` — default `true` in development, `false` otherwise
- `SOLID_QUEUE_CLEAR_AFTER` — days; default `7` in development, `1` otherwise
- `SOLID_QUEUE_HEARTBEAT_INTERVAL` — seconds; default `60`
- `SOLID_QUEUE_ALIVE_THRESHOLD` — seconds; default `300`
- `SOLID_QUEUE_SHUTDOWN_TIMEOUT` — seconds; default `5`

Thread errors are logged as `[SolidQueue] Thread error: ...` and reported with `Rails.error.report`.

### 4. Database Configuration (`config/database.yml`)

```yaml
development:
  primary:
    database: storage/recall_development.sqlite3
  queue:
    database: storage/recall_development_queue.sqlite3
    migrations_paths: db/queue_migrate
    schema_dump: queue_schema.rb

production:
  primary:
    database: storage/recall_production.sqlite3
  cache:
    database: storage/recall_production_cache.sqlite3
    migrations_paths: db/cache_migrate
    schema_dump: cache_schema.rb
  queue:
    database: storage/recall_production_queue.sqlite3
    migrations_paths: db/queue_migrate
    schema_dump: queue_schema.rb
  cable:
    database: storage/recall_production_cable.sqlite3
    migrations_paths: db/cable_migrate
    schema_dump: cable_schema.rb
```

In production and development the queue connection is selected with `config.solid_queue.connects_to = { database: { writing: :queue } }`. In test the queue tables use the test database.

### 5. Puma integration (`config/puma.rb`)

In production `config/puma.rb` defaults:

```ruby
ENV["SOLID_QUEUE_IN_PUMA"] ||= "true"
plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"] == "true"
```

Use `JOB_CONCURRENCY` for worker processes, and `threads` in `config/queue.yml` for threads.

Set `SOLID_QUEUE_IN_PUMA=false` to run jobs in a separate `bin/jobs` process instead.

## 🚀 Setup Instructions

The required files are already checked in:

- `config/initializers/solid_queue.rb`
- `config/queue.yml`
- `config/recurring.yml`
- `db/queue_schema.rb`
- `bin/jobs`

```bash
# Create/migrate the databases (including the queue database)
bin/rails db:prepare

# Validate the Solid Queue configuration
bundle exec rake solid_queue:check

# Start the supervisor (when not running inside Puma)
bin/jobs

# Enqueue a job (in production; see below for development)
bin/rails runner "MyJob.perform_later"   # the class of your job
```

No database server is required: the queue database is another SQLite file in `storage/`.

## 🔧 Configuration Options

| Variable | Default | Purpose |
|----------|---------|---------|
| `SOLID_QUEUE_IN_PUMA` | `true` in production | Run the supervisor inside Puma |
| `JOB_CONCURRENCY` | `1` | Worker processes in `config/queue.yml` |
| `SOLID_QUEUE_SILENCE_POLLING` | `true` production, `false` otherwise | Silence polling logs |
| `SOLID_QUEUE_PRESERVE_FINISHED` | `true` development, `false` otherwise | Keep finished jobs |
| `SOLID_QUEUE_CLEAR_AFTER` | `7` development, `1` otherwise | Days to keep finished jobs |
| `SOLID_QUEUE_HEARTBEAT_INTERVAL` | `60` | Process heartbeat interval (seconds) |
| `SOLID_QUEUE_ALIVE_THRESHOLD` | `300` | Process liveness threshold (seconds) |
| `SOLID_QUEUE_SHUTDOWN_TIMEOUT` | `5` | Graceful shutdown timeout (seconds) |

## 🎛️ Usage Examples

### Development (Default)

```bash
# Jobs run inside the server process (Rails' async adapter), not in Solid Queue
bin/rails server
```

Only production sets `config.active_job.queue_adapter = :solid_queue`. To try Solid Queue in development, set it temporarily in `config/environments/development.rb` and run `bin/jobs` next to the server.

### Production with In-Puma Jobs

```bash
export SOLID_QUEUE_IN_PUMA=true
export JOB_CONCURRENCY=2
```

### Production with a Separate Supervisor

```bash
export SOLID_QUEUE_IN_PUMA=false
bin/jobs
```

## 🔍 Verification

```bash
# Validate the current configuration
bundle exec rake solid_queue:check

# Verify the configured database and queue tables
bin/rails runner 'puts SolidQueue::Job.table_name'

# Start the supervisor
bin/jobs

# Check the health endpoint (includes SolidQueue::VERSION)
curl http://localhost:3000/health
```

Configuration is also covered by `test/unit/solid_databases_configuration_test.rb`.

## Related documentation

- [Environment Configuration](configuration.md) — all variables
- [Database](database.md) — the SQLite files

---

[Documentation Index](README.md) · *Last updated: December 28, 2026 at 11:18 PM UTC*
