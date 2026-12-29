# This configuration file will be evaluated by Puma. The top-level methods that
# are invoked here are part of Puma's configuration DSL. For more information
# about methods provided by the DSL, see https://puma.io/puma/Puma/DSL.html.
#
# Puma starts a configurable number of processes (workers) and each process
# serves each request in a thread from an internal thread pool.
#
# You can control the number of workers using ENV["WEB_CONCURRENCY"]. You
# should only set this value when you want to run 2 or more workers. The
# default is already 1. You can set it to `auto` to automatically start a worker
# for each available processor.
#
# The ideal number of threads per worker depends both on how much time the
# application spends waiting for IO operations and on how much you wish to
# prioritize throughput over latency.
#
# As a rule of thumb, increasing the number of threads will increase how much
# traffic a given process can handle (throughput), but due to CRuby's
# Global VM Lock (GVL) it has diminishing returns and will degrade the
# response time (latency) of the application.
#
# The default is set to 3 threads as it's deemed a decent compromise between
# throughput and latency for the average Rails application.
#
# Any libraries that use a connection pool or another resource pool should
# be configured to provide at least as many connections as the number of
# threads. This includes Active Record's `pool` parameter in `database.yml`.
# An empty setting in .env.local counts as not set.
threads_count = ENV.fetch("RAILS_MAX_THREADS", nil).to_i
threads_count = 3 unless threads_count.positive?
threads threads_count, threads_count

# Specifies the `port` that Puma will listen on to receive requests; default is 3000.
port ENV.fetch("PORT") { 3000 }

# Rails environment configuration - follows Rails 7.2+ conventions
rails_env = ENV.fetch("RAILS_ENV") { "development" }
environment rails_env

# Allow puma to be restarted by `bin/rails restart` command.
plugin :tmp_restart

# Configure environment-specific settings
case rails_env
when "production"
  # Production-specific settings
  preload_app!
  ENV["SOLID_QUEUE_IN_PUMA"] ||= "true"
when "development"
  # Development-specific settings - generous timeout for debugging
  worker_timeout 3600
end

# Run the Solid Queue supervisor inside Puma for single-server deployments.
# Must come after the environment settings above, which decide the default.
# Set SOLID_QUEUE_IN_PUMA=false when jobs run in a separate bin/jobs process.
plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"] == "true"
