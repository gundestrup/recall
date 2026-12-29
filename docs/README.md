<!-- Generated from docs/templates/index.md.erb. Edit the template, then run `make update-readmes`. -->

# Documentation Index

Welcome to the recall documentation center! This directory contains documentation for all aspects of the application.

## 📚 Documentation Structure

### 🔧 Development & Setup

- [**Testing Documentation**](tests.md) — test workflow, isolation, coverage and current results
- [**Development Guide**](../README.development.md) — local development setup and workflow
- [**Gems & Dependencies**](gems.md) — key Ruby gems and versions
- [**Helper Methods**](helpers.md) — application helper methods and utilities
- [**Icon System**](icon.md) — Lucide icon usage and configuration
- [**Stimulus Framework**](stimulus.md) — Stimulus controllers
- [**Statistics**](statistics.md) — site statistics and how they are cached
- [**Template System**](template.md) — documentation template system guide
- [**Binstubs & Rake Tasks**](scripts-and-tasks.md) — binstubs and Rake tasks

### ⚙️ Configuration & Deployment

- [**Environment Configuration**](configuration.md) — environment variables and setup
- [**Database**](database.md) — SQLite, FTS5, schema and seeds
- [**Solid Queue Configuration**](solid-queue.md) — background jobs
- [**Caching**](caching.md) — HTTP, fragment and low-level caching rules
- [**Database Backup Guide**](backup.md) — SQLite backup, restore and copying data

### 🔐 Security & Quality

- [**Authentication Guide**](authentication.md) — Devise, CanCanCan, rate limiting and health endpoint security
- [**Import/Export Authorization**](import-export-authorization.md) — export and import permissions
- [**Code Quality & Security**](quality.md) — quality tools, standards and CI checks
- [**Security Policy**](../SECURITY.md) — reporting and security policies

### 📖 Additional Resources

- [**Contributing Guide**](../CONTRIBUTING.md) — how to contribute to the project
- **Decision Records** — why things are the way they are
  - [Gems, sitemap, rate limits and SQLite](decisions/2026-12-gems-sitemap-rate-limit.md)
  - [Spaced repetition with FSRS](decisions/2026-12-spaced-repetition-fsrs.md)
  - [Agent skills and documentation](decisions/2026-12-agent-skills-and-documentation.md)
- [**Changelog**](../CHANGELOG.md) — what has changed
- [**TODO**](../README.todo.md) — planned work
- [**Main README**](../README.md) — project overview
- [**License**](../LICENSE) — AGPL-3.0-or-later

## 🚀 Quick Navigation

### For New Users

1. Start with the [main README](../README.md) for the project overview
2. Check the [Development Guide](../README.development.md) for setup instructions
3. Review [Environment Configuration](configuration.md) for configuration

### For Developers

1. [Testing Documentation](tests.md) — testing workflow and coverage
2. [Code Quality & Security](quality.md) — development standards
3. [Authentication Guide](authentication.md) — user management and authorization
4. [Database](database.md) — SQLite and search

### For System Administrators

1. [Environment Configuration](configuration.md) — production setup
2. [Database Backup Guide](backup.md) — backup and recovery
3. [Solid Queue Configuration](solid-queue.md) — background jobs
4. [Security Policy](../SECURITY.md) — security procedures

## 📝 Contributing to Documentation

When contributing to documentation:

1. **Use clear structure**: follow the existing format and organization
2. **Include examples**: provide code examples and practical use cases
3. **Keep updated**: ensure documentation matches the current implementation
4. **Test links**: verify all internal links work correctly
5. **Use consistent formatting**: follow markdown conventions
6. **Update templates**: docs generated from `docs/templates/` must be changed in the template, then regenerated with `make update-readmes`

## 🆘 Getting Help

1. **Check documentation**: start with the relevant guide above
2. **Search issues**: look for existing GitHub issues
3. **Create an issue**: open a new issue with a detailed description
4. **Contact maintainers**: reach out to project maintainers

---

*Last updated: December 29, 2026 at 08:42 AM UTC*
*Application: recall*
