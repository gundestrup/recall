# Makefile for Recall project maintenance

.PHONY: help test update-stats update-readmes clean quality status all

# Default target
help:
	@echo "Available commands:"
	@echo "  make test         - Run all tests"
	@echo "  make update-stats - Update all test statistics with real data (optimized)"
	@echo "  make update-readmes - Update README files from templates only"
	@echo "  make clean        - Clean temporary files"
	@echo "  make quality      - Run quality checks"
	@echo "  make status       - Show project status"
	@echo "  make all          - Update statistics and show status"

# Run all tests
test:
	bundle exec rails test

# Update all test statistics (footer, header, tables) - FAST OPTIMIZED
update-stats:
	@echo "🚀 Running optimized test statistics update..."
	# Run optimized tests and cache output
	bundle exec rails test 2>&1 > .test_output_cache.txt || true
	# Update statistics using cached data
	ruby lib/test_statistics_updater.rb templates
	# Update README files from templates
	ruby lib/test_statistics_updater.rb update-readmes-only
	# Clean up cache
	rm -f .test_output_cache.txt
	@echo "✅ All test statistics updated with real data!"

# Update README files from templates only (no test collection)
update-readmes:
	ruby lib/test_statistics_updater.rb update-readmes-only
	@echo "✅ README files updated with current template data!"

# Clean temporary files
clean:
	find . -name "*.bak" -delete
	find . -name "*.tmp" -delete
	find . -name ".DS_Store" -delete
	find . -name ".test_output_cache.txt" -delete
	@echo "✅ Temporary files cleaned!"

# Run quality checks
quality:
	./bin/check-all
	@echo "✅ Quality checks completed!"

# Quick status check (optimized - no test execution)
status:
	@echo "📊 Project Status:"
	@echo "Ruby: $(shell ruby -v | cut -d' ' -f2)"
	@echo "Rails: $(shell bundle exec rails -v | cut -d' ' -f2)"
	@echo "Files: $(shell find . -name '*.md' | wc -l | tr -d ' ') .md files"
	@if [ -f "docs/data/test_data_current.yml" ]; then \
		echo "Tests: $(shell grep 'test_runs:' docs/data/test_data_current.yml | cut -d' ' -f2) runs, $(shell grep 'test_assertions:' docs/data/test_data_current.yml | cut -d' ' -f2) assertions"; \
	else \
		echo "Tests: No test data available (run 'make update-stats')"; \
	fi

# Update statistics and show status
all: update-stats status
