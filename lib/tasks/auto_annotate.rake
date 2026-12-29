# Auto-annotate models, routes, and fixtures after migrations
# This task runs automatically after db:migrate and db:rollback
# Uses modern AnnotateRb gem (maintained alternative to annotate)

namespace :db do
  desc "Auto-annotate models and routes after schema changes"
  task auto_annotate: :environment do
    puts "📝 Auto-annotating models and routes..."

    # Annotate models with modern AnnotateRb options
    model_success = system(
      "bundle exec annotaterb models " \
      "--exclude tests,fixtures,factories " \
      "--show-migration " \
      "--show-foreign-keys " \
      "--show-indexes " \
      "--classified-sort"
    )

    if model_success
      puts "✅ Models annotated successfully"
    else
      puts "⚠️  Model annotation failed (may not be needed)"
    end

    # Annotate routes with timestamp
    route_success = system(
      "bundle exec annotaterb routes " \
      "--timestamp"
    )

    if route_success
      puts "✅ Routes annotated successfully"
    else
      puts "⚠️  Route annotation failed"
    end

    puts "🎉 Auto-annotation completed!"
  end
end

# Runs after the migration, so the annotations show the new columns. AnnotateRb is only installed in development.
if Rails.env.development?
  %w[db:migrate db:rollback].each do |name|
    Rake::Task[name].enhance { Rake::Task["db:auto_annotate"].invoke }
  end
end
