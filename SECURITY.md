# Security Policy

## Supported Versions

Recall is maintained on its current stack:

- **Ruby**: 3.4.13
- **Rails**: 8.1.4.1
- **Database**: SQLite with FTS5 search

Security fixes are applied to the current release line.

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues,
discussions or pull requests.** Report them privately before disclosing them
publicly.

### How to Report

- **GitHub**: [open a private security advisory](../../security/advisories/new)
- **Or email**: <security@irecall.dk>
- **Subject**: `Security Vulnerability Report - [Brief Description]`

### What to Include

- **Description**: detailed description of the vulnerability
- **Impact**: potential impact on users and data
- **Steps to reproduce**: clear reproduction steps
- **Environment**: version information and affected components
- **Proof of concept**: a minimal proof of concept, if possible

### Response Time

- **Initial response**: within 48 hours
- **Detailed assessment**: within 7 days
- **Fix timeline**: based on severity assessment
- **Public disclosure**: after the fix is deployed

## Security Features

### Authentication & Authorization

- **Devise**: bcrypt password hashing, email confirmation, recoverable
  passwords, rememberable tokens, lockable accounts and trackable sign-ins
- **Two-step sign-in** (optional): a code from an authenticator app, with one-time backup codes (`devise-two-factor`)
- **Account safety**: sign-up does not reveal whether an address is registered, a changed password or address sends a
  warning, and deleting your account needs the password
- **API keys** (no API is open yet): made by admins, stored only as a hash, shown once, read-only and revocable
- **Error dashboard** (`/admin/errors`): admins only; secrets and email addresses are filtered; kept 30 days
- **CanCanCan**: role-based authorization in `app/models/ability.rb`;
  the admin area requires the admin role
- **Session security**: encrypted Rails session cookie,
  `protect_from_forgery with: :exception`

### Rate Limiting

Rails' built-in `rate_limit` is used through the `RateLimited` concern
(Rack::Attack is not used):

- sign-in: 5 attempts per 20 seconds per IP and per email
- password reset, confirmation and unlock emails: 3 of each per hour per IP, and 100 of each per day from all IPs
  together
- sign-up: 5 per hour per IP, and 100 per day from all IPs together
- deleting your account: 10 per hour per IP
- all requests: 300 per 5 minutes per IP
- Content Security Policy reports: 30 per 5 minutes per IP, counted separately

Counts live in the shared Rails cache (Solid Cache in production), so limits
hold across Puma workers. Throttled requests are logged.

Sign-up also has Cloudflare Turnstile, when its keys are set, and a hidden field that only programs fill in (see
[False sign-ups](docs/authentication.md#false-sign-ups)).

### Data Protection

- **SQL injection prevention**: ActiveRecord parameterized queries
- **XSS protection**: Rails auto-escaping and Action Text sanitization;
  no `.html_safe` on user content
- **CSRF protection**: enabled on forms and state-changing requests
- **Input validation**: strong parameters and model validations
- **Parameter filtering**: passwords and tokens are filtered from logs
- **Secrets**: `SECRET_KEY_BASE`, SMTP credentials and `HEALTH_CHECK_API_KEY`
  come from environment variables; `.env*` files are git-ignored except the
  `.erb` templates and the empty `.env.example`

### Browser features

Every page from the app carries a `Permissions-Policy` header that switches off the camera, microphone, location,
payment and other features the app does not use (`config/initializers/permissions_policy.rb`).

### Content Security Policy

The policy in `config/initializers/content_security_policy.rb` is sent in
**report-only** mode, so it does not block anything yet.

- Scripts may come only from recall itself; the two inline importmap scripts
  are allowed by hash. Inline styles are allowed, because Turbo and Trix need
  them.
- Browsers post violations to `/csp-violation-reports`, which logs them
  without query strings: `grep "\[csp\]"` in the log. Reports are limited to
  30 per 5 minutes per IP.
- To enforce the policy, remove `content_security_policy_report_only` once
  the log shows no violations from real pages. Look out for cards with
  pictures from other sites, which would no longer load.

### Transport & Operations

- **HTTPS**: production sets `config.assume_ssl = true`; `FORCE_SSL=true`
  enables `config.force_ssl`
- **Health endpoints**: `/up` is the unauthenticated Rails health check;
  `/health` requires `X-API-Key` matching `HEALTH_CHECK_API_KEY` in
  production (returns `401` when no key is configured, and `503` when a
  check fails)
- **Database backups**: use SQLite's `.backup` command; never copy a live
  database file (see [Database Backup Guide](docs/backup.md))
- **SQLite files**: stored in `storage/`, which must be a persistent volume;
  `.gitignore` excludes `storage/*` and secrets

### Dependency Security

- **Brakeman**: Rails security scanning (advisory in `./bin/check-security`,
  critical in CI)
- **bundler-audit**: gem vulnerability audit (critical)
- **importmap audit**: JavaScript dependency audit (critical)
- **CI**: `.github/workflows/ci.yml` runs security checks on pushes and pull
  requests to `master` and `develop`
- **Updates**: keep dependencies updated and apply security patches promptly

## Severity Classification

### Critical

- Remote code execution
- Data breach

### High

- Privilege escalation
- Information disclosure
- Denial of service
- Session hijacking

### Medium

- Cross-site scripting (XSS)
- Cross-site request forgery (CSRF)
- Local file inclusion
- Business logic flaws

### Low

- Non-sensitive information disclosure
- Missing security headers
- Configuration issues
- Minor vulnerabilities

## Security Best Practices

### For Developers

- Follow secure coding practices and review CanCanCan abilities for new actions
  and resources.
- Use parameterized queries and strong parameters.
- Validate all user input.
- Do not weaken authentication, authorization, rate limiting, CSP or audit
  logging to make tests pass.
- Never log passwords, tokens, credentials or other secrets.
- Keep dependencies updated.

### For Users

- Use strong, unique passwords.
- Keep software updated.
- Report suspicious activity to security@irecall.dk.
- Use secure connections (HTTPS).

### For Administrators

- Set `SECRET_KEY_BASE`, `APP_HOST` and SMTP variables in production.
- Set `HEALTH_CHECK_API_KEY` before exposing `/health`.
- Mount `storage/` as a persistent volume and schedule regular SQLite backups.
- Monitor logs and keep the system updated.
- Apply the principle of least privilege.

## Responsible Disclosure

We coordinate with security researchers to ensure responsible disclosure:

- report vulnerabilities privately
- do not exploit the vulnerability or access more data than necessary to
  demonstrate it
- allow time for assessment and a fix before public disclosure
- we credit researchers for responsible disclosure when appropriate

## Security Incidents

1. **Detection**: security incident is detected
2. **Assessment**: impact and scope assessment
3. **Containment**: containment and mitigation
4. **Eradication**: root cause analysis and fix
5. **Recovery**: system recovery and monitoring
6. **Lessons learned**: post-incident review and improvements

## Security Resources

### Documentation

- **[Authentication Guide](docs/authentication.md)** — Devise, CanCanCan,
  rate limiting and health endpoint security
- **[Code Quality & Security](docs/quality.md)** — security tools and checks
- **[Environment Configuration](docs/configuration.md)** — secrets and
  environment variables
- **[Import/Export Authorization](docs/import-export-authorization.md)** —
  import/export permissions
- **[Database Backup Guide](docs/backup.md)** — backup and restore
- **[Contributing Guide](CONTRIBUTING.md)** — security standards for
  contributors

### Tools Used

- **Brakeman** — Rails security scanner
- **bundler-audit** — gem vulnerability scanner
- **importmap audit** — JavaScript dependency audit

### External Resources

- **[OWASP Top 10](https://owasp.org/www-project-top-ten/)** — web application
  security risks
- [Ruby on Rails Security Guide](https://guides.rubyonrails.org/security.html)
  — Rails security best practices

## Current Verification

See [testing documentation](docs/tests.md) for the latest verified full-suite
result and [quality documentation](docs/quality.md) for security-check
commands. A passing test suite is not a security certification.
