# Contributing to Recall

Thank you for your interest in contributing to the Recall application! This guide helps you get started and follow the project's standards.

## 🚀 Quick Start

Follow the [Development Guide](README.development.md#-quick-start) to install the prerequisites and set up the database. Then check your setup:

```bash
bundle exec rails test
```

## 🧪 Testing Requirements

All contributions should include tests for changed behavior.

```bash
# Run the full suite (parallel by default; excludes browser system tests)
bundle exec rails test

# Run a focused test
bundle exec rails test test/unit/card_test.rb

# Run browser system tests
bin/rails test:system

# Run with coverage
COVERAGE=1 bundle exec rails test

# Opt-in timing tests (serial)
PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bundle exec rails test test/integration/*performance_test.rb

# Run all quality, security and test checks
./bin/check-all
```

### Testing Expectations

- Use **Rails/Minitest** (`test "..." do`), YAML fixtures and the existing test helpers.
- Add model/unit, service, controller, integration or system tests at the level appropriate to the change.
- Aim for high line and branch coverage on new code; CI uploads SimpleCov results to Codecov.
- Keep real-world seed tests isolated: load seeds in `setup` with `use_transactional_tests = true` (see `test/integration/real_world_integration_test.rb`).
- Do not weaken authentication, authorization, rate limiting or audit logging to make tests pass.
- See [Testing Documentation](docs/tests.md) for the full workflow, isolation rules and SimpleCov accumulation behavior.

### Testing Patterns

#### Model Tests

```ruby
# test/unit/example_test.rb
class ExampleTest < ActiveSupport::TestCase
  test "requires a name" do
    example = Example.new
    assert_not example.valid?
    assert_includes example.errors[:name], "can't be blank"
  end
end
```

#### Service Tests

```ruby
# test/services/example_service_test.rb
class ExampleServiceTest < ActiveSupport::TestCase
  test "processes data" do
    result = ExampleService.new(data).call
    assert result
  end
end
```

#### System Tests

```ruby
# test/system/example_test.rb
class ExampleTest < ApplicationSystemTestCase
  test "completes a user workflow" do
    sign_in users(:one)
    visit example_path
    click_on "Create Example"
    fill_in "Name", with: "Test Example"
    click_on "Save"
    assert_text "Example was successfully created"
  end
end
```

## 🔧 Code Quality Standards

Before submitting, run all quality checks:

```bash
# Complete quality, security and test suite
./bin/check-all

# Individual checks
./bin/check-quality      # RuboCop (critical), Reek (advisory), annotations
./bin/check-security     # Brakeman, bundler-audit, importmap audit
./bin/check-tests        # test suite
./bin/check-annotations  # AnnotateRb model and route annotations
./bin/check-deprecations # Ruby/Rails deprecation scan
```

### Code Style

- Follow **RuboCop Rails Omakase** (`bundle exec rubocop`).
- Use semantic naming for methods and variables.
- Keep methods small and focused.
- Preserve existing comments; add comments only where behavior is non-obvious.
- Prefer small, focused changes over broad refactors.

### Security Standards

- Sanitize all user input and use strong parameters.
- Use parameterized queries (ActiveRecord handles this).
- Keep CanCanCan abilities intact for new actions and resources.
- Follow OWASP security guidelines.
- Never log passwords, tokens, credentials or other secrets.

## 📁 Project Structure

```
app/
├── controllers/          # Request handling (including admin/ and users/)
├── models/               # Business logic and data
│   └── concerns/         # Shared model functionality
├── services/             # Business logic services (import/export, search)
├── jobs/                 # Solid Queue jobs
├── helpers/              # View helpers
├── javascript/           # Stimulus controllers
├── views/                # ERB templates
└── assets/               # Bulma/Dart Sass and images
test/
├── unit/                 # Model tests
├── models/               # Model tests
├── services/             # Service object tests
├── controllers/          # Controller tests
├── integration/          # Cross-component and real-world tests
├── system/               # Browser tests (Capybara/Selenium)
├── jobs/, mailers/, helpers/, channels/, lib/, support/
config/
├── routes.rb             # Application routes
├── locales/              # en.yml and da.yml
├── initializers/         # Rails and gem configuration
└── database.yml          # SQLite databases
docs/                     # Documentation and templates
db/
├── schema.rb             # SQLite schema
├── migrate/              # Baseline and later migrations
├── seeds/sample/         # Made-up sample data loaded by db:seed
└── queue_schema.rb, cache_schema.rb, cable_schema.rb
```

### Architecture Patterns

- **MVC architecture**: standard Rails pattern
- **Service objects**: import/export and search logic
- **Model concerns**: shared functionality (Searchable, StatisticsConcern, etc.)
- **Stimulus controllers**: JavaScript interactions
- **Helpers**: reusable view logic

## 🔄 Development Workflow

### 1. Create a Feature Branch

```bash
git checkout -b feature/your-feature-name
```

### 2. Make Changes

- Write clean, readable code.
- Add or update tests.
- Follow existing patterns.
- Update documentation (and templates) if needed.

### 3. Run Quality Checks

```bash
./bin/check-all
```

### 4. Commit Changes

```bash
git add .
git commit -m "Add feature: brief description of changes"
```

### 5. Create a Pull Request

- Provide a clear description of the changes.
- Include test coverage details.
- Reference related issues.
- Ensure CI checks pass.

## 📝 Coding Standards

### Ruby/Rails Guidelines

- Use Ruby 3.4.13 syntax and features.
- Follow Rails 8.1.4.1 conventions.
- Use semantic method names and proper error handling.
- Use `bin/rails` / `bundle exec` so commands run against locked dependencies.

#### Model Example

```ruby
class Example < ApplicationRecord
  include Searchable, Timestampable
  belongs_to :user
  has_many :items, dependent: :destroy
  validates :name, presence: true, length: { maximum: 255 }
  validates :user, presence: true
  scope :recent, -> { order(created_at: :desc) }
  scope :by_user, ->(user) { where(user: user) }

  def display_name
    name.titleize
  end
end
```

#### Controller Example

```ruby
class ExamplesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_example, only: [ :show, :edit, :update, :destroy ]
  before_action :authorize_example!, only: [ :edit, :update, :destroy ]

  def index
    @examples = current_user.examples.recent
  end

  private

  def set_example
    @example = Example.find(params[:id])
  end

  def authorize_example!
    authorize! :manage, @example
  end
end
```

### JavaScript/Stimulus Guidelines

- Use Stimulus controllers for interactions.
- Keep JavaScript minimal and focused.
- Use Turbo for navigation and forms.
- Use modern ES6+ syntax.
- Register controllers in `app/javascript/controllers/index.js` via Importmap.

#### Stimulus Controller Example

```javascript
// app/javascript/controllers/example_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "output"]
  static values = { count: Number }

  connect() {
    this.updateDisplay()
  }

  increment() {
    this.countValue++
    this.updateDisplay()
  }

  updateDisplay() {
    this.outputTarget.textContent = this.countValue
  }
}
```

### CSS/Bulma Guidelines

- Use Bulma components and modifiers before adding custom CSS.
- Keep custom styles in `app/assets/stylesheets/application.scss`.
- Use Bulma's semantic color variables and native light/dark themes.
- Ensure layouts remain responsive across mobile and desktop breakpoints.

## 🔍 Testing Best Practices

### Test Organization

- **Unit/model tests** for individual components
- **Service tests** for business logic
- **Controller tests** for request/response behavior
- **Integration tests** for component interactions and real-world data
- **System tests** for browser user workflows

### Test Data Management

- Use Rails fixtures for consistent shared test data.
- Create records explicitly for edge cases.
- Keep tests isolated; no shared mutable state between tests.
- Clean up data created outside transactional tests.

## 📚 Documentation

### When to Update Documentation

- Adding new features
- Changing existing behavior
- Updating dependencies or versions
- Modifying architecture or configuration

### Documentation Files

- `README.md` — project overview (generated from `docs/templates/README.md.erb`)
- `README.development.md` — development guide (generated from its template)
- `docs/tests.md` — testing workflow and current results
- `docs/gems.md` — dependency inventory
- `docs/configuration.md` — environment variables
- `docs/database.md` — SQLite and search notes
- `docs/caching.md` — caching rules
- `docs/authentication.md` — authentication and authorization
- `docs/quality.md` — quality tools and standards
- `docs/decisions/` — project decision records

Documents generated from `docs/templates/` should be changed in the template and regenerated with `make update-readmes` (or `ruby lib/test_statistics_updater.rb update-readmes-only`).

## 🚀 Pull Request Guidelines

### PR Requirements

- All tests and checks pass.
- Documentation is updated when needed.
- Commit messages are clear.
- The PR title and description are descriptive.

### PR Template

```markdown
## Description
Brief description of changes made.

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Breaking change
- [ ] Documentation update

## Testing
- [ ] All tests pass
- [ ] New tests added
- [ ] Coverage maintained

## Checklist
- [ ] Code follows project standards
- [ ] Self-review completed
- [ ] Documentation updated
- [ ] Quality checks pass
```

## 📦 Releases

Versions follow [Semantic Versioning](https://semver.org/): the first number goes up when
someone who runs the site must do something by hand, the second for new features and the
third for fixes. `VERSION` is `0.0.0` until the first release; `major` then makes it `1.0.0`.

1. Raise the number with `patch`, `minor` or `major`. This changes `VERSION`, moves the
   lines under Unreleased in `CHANGELOG.md` to a heading with the number and the date, and
   regenerates the docs from `docs/templates/`, so they show the current gem versions:

   ```bash
   bin/rails 'version:bump[patch]'
   ```

2. Commit the changed files and get them on the default branch.
3. Tag that commit with `v` and the number, and push the tag:

   ```bash
   git tag v1.2.0
   ```

   ```bash
   git push origin v1.2.0
   ```

GitHub then checks that the tag, `VERSION` and the changelog agree, runs everything CI
checks and publishes the release (`.github/workflows/release.yml`). Its notes are the
changelog of that version. If a check fails, nothing is published: delete the tag, fix the
problem and tag again. A release does not deploy anything.

## 🤝 Community Guidelines

- Be respectful and inclusive.
- Provide constructive feedback.
- Welcome newcomers and help them learn.
- Focus on what is best for the community.

### Getting Help

- Check the existing documentation first.
- Search GitHub issues for similar problems.
- Ask questions in discussions or issues.

---

## Current Verification

See [testing documentation](docs/tests.md) for the latest verified full-suite result and [quality documentation](docs/quality.md) for the project's check workflow. Passing local tests do not imply production readiness.
