---
name: recall-jobs
description: Use when adding, scheduling, running or debugging background jobs in the Recall Rails app — Active Job, Solid Queue, recurring tasks, bin/jobs, the queue database, retries and failed jobs.
---

# Recall Background Jobs

`docs/solid-queue.md` is canonical for settings and environment variables.

## Which adapter runs

| Environment | Adapter | Meaning |
|---|---|---|
| Development | `:async` (Rails default) | Jobs run inside the server process. `bin/jobs` does not see them |
| Test | `:test` | Nothing runs unless the test uses `perform_enqueued_jobs` |
| Production | `:solid_queue` | Runs inside Puma (`SOLID_QUEUE_IN_PUMA`), own SQLite file |

To try Solid Queue in development, set `config.active_job.queue_adapter = :solid_queue` temporarily and run `bin/jobs`.

## Adding a job

1. Inherit from `ApplicationJob`. It gives retries, logging and `enqueue_after_transaction_commit`.
2. Pass records or ids, never passwords, tokens or file contents: **the arguments are written to the log**.
3. Make it safe to run twice, because it can be retried.
4. Keep write transactions short. SQLite has one writer at a time, and web requests wait for it.
5. Add a test in `test/jobs/`.

## Scheduling

Add an entry under `production:` in `config/recurring.yml`. `test/unit/recurring_tasks_test.rb` checks that the schedule can be read. Then run `bundle exec rake solid_queue:check`.

## Gotchas

- The app's own job is `AccountMailJob` (the Devise emails, queued by `User#send_devise_notification`). It is not an
  `ApplicationJob`, whose log line would show the secret links. Tests run it with `perform_enqueued_jobs`.
- Otherwise what runs is the live updates, Active Storage and the recurring tasks, such as `clear_solid_queue_finished_jobs`.
- `pile.popularity` counts how often the learn page is opened. A job must not recalculate it.
- A job is dropped if the transaction that queued it rolls back.
- Broadcasts from `RealtimeBroadcastable` are jobs too, except removals. A large import creates many.
- `config/queue.yml`, `config/recurring.yml`, `config/initializers/solid_queue.rb` and `db/queue_schema.rb` must agree. After a gem upgrade, run `bin/rails solid_queue:update` and review the result.
- `/health` in production reports on Solid Queue. Failed jobs are in `SolidQueue::FailedExecution`.

## Tests

`test/jobs/`, `test/unit/recurring_tasks_test.rb`, `test/unit/solid_databases_configuration_test.rb`. Do not start `bin/jobs` for the test suite.
