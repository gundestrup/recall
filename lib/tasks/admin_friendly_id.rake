# frozen_string_literal: true

namespace :admin do
  # Only records without a slug: a new slug changes the address, and old links to the page would stop working.
  desc "Generate missing FriendlyID slugs with admin-friendly output"
  task slugs_generate: :environment do
    puts "🔧 Generating FriendlyID slugs for admin dashboard..."
    puts "=" * 50

    results = {}
    total_count = 0
    total_errors = 0

    [ CategoryType, Category, Pile, Card ].each do |model_class|
      model_name = model_class.name
      count = 0
      errors = []

      begin
        model_class.where(slug: [ nil, "" ]).find_each do |record|
          begin
            record.slug = nil
            record.save(validate: false)
            count += 1
          rescue => e
            errors << {
              id: record.id,
              name: (record.respond_to?(:name) ? record.name : record.respond_to?(:head) ? record.head : "Unknown"),
              error: e.message,
            }
          end
        end

        results[model_name] = {
          count: count,
          errors: errors,
          success: errors.empty?,
        }

        total_count += count
        total_errors += errors.size

        if errors.empty?
          puts "✅ #{model_name}: #{count} slugs generated successfully"
        else
          puts "⚠️  #{model_name}: #{count} slugs generated, #{errors.size} errors"
        end

      rescue => e
        results[model_name] = {
          count: 0,
          errors: [ { error: "Failed to process #{model_name}: #{e.message}" } ],
          success: false,
        }
        puts "❌ #{model_name}: Failed - #{e.message}"
        total_errors += 1
      end
    end

    puts "=" * 50
    puts "📊 SUMMARY:"
    puts "   Total slugs generated: #{total_count}"
    puts "   Total errors: #{total_errors}"
    puts "   Status: #{total_errors.zero? ? '✅ SUCCESS' : '⚠️  PARTIAL SUCCESS'}"

    if total_errors > 0
      puts "\n🔍 ERROR DETAILS:"
      results.each do |model_name, result|
        if result[:errors].any?
          puts "\n#{model_name} errors:"
          result[:errors].each do |error|
            if error[:id]
              puts "   - Record #{error[:id]} (#{error[:name]}): #{error[:error]}"
            else
              puts "   - #{error[:error]}"
            end
          end
        end
      end
    end

    puts "=" * 50
    puts "🎉 Slug generation completed!"

    # Return results as JSON for potential admin dashboard consumption
    if ENV["ADMIN_DASHBOARD"] == "true"
      puts "\n📋 JSON OUTPUT FOR ADMIN DASHBOARD:"
      puts results.to_json
    end
  end

  desc "Check slug status for admin dashboard"
  task slugs_check: :environment do
    puts "🔍 Checking slug status for admin dashboard..."
    puts "=" * 50

    results = {}

    [ CategoryType, Category, Pile, Card ].each do |model_class|
      model_name = model_class.name
      total = model_class.count
      with_slugs = model_class.where.not(slug: nil).count
      without_slugs = total - with_slugs

      results[model_name] = {
        total: total,
        with_slugs: with_slugs,
        without_slugs: without_slugs,
        percentage: total > 0 ? (with_slugs.to_f / total * 100).round(1) : 0,
      }

      status = without_slugs.zero? ? "✅ Complete" : "⚠️  #{without_slugs} missing"
      puts "#{model_name}: #{with_slugs}/#{total} (#{results[model_name][:percentage]}%) #{status}"
    end

    puts "=" * 50
    puts "📊 SLUG STATUS SUMMARY:"

    if ENV["ADMIN_DASHBOARD"] == "true"
      puts "\n📋 JSON OUTPUT FOR ADMIN DASHBOARD:"
      puts results.to_json
    end
  end
end
