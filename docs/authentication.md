<!-- Generated from docs/templates/README.authentication.md.erb. Edit the template, then run `make update-readmes`. -->

# 🔐 Authentication & Authorization Documentation

This document covers the authentication and authorization systems implemented in the Recall application.

## 🎯 Overview

Recall uses **Devise** for authentication and **CanCanCan** for authorization. Sign-ins are counted by Devise, and request throttling uses Rails' built-in `rate_limit` through the `RateLimited` concern.

## 🔐 Authentication

### Devise Modules

`User` enables:

- `database_authenticatable` — email/password sign-in
- `registerable` — sign-up and account updates
- `recoverable` — password reset by email
- `rememberable` — "remember me" tokens
- `validatable` — email and password validation
- `confirmable` — email confirmation (accounts are confirmed by email)
- `lockable` — account locking after repeated failed attempts
- `trackable` — sign-in count and IP tracking

### Configuration

`config/initializers/devise.rb` configures:

- authentication key: `email` (case-insensitive, whitespace stripped)
- password length: `12..128`
- email format: `/\A[^@\s]+@[^@\s]+\z/`
- `paranoid = true` (password reset, confirmation and unlock forms do
  not reveal whether an email has an account)
- `reconfirmable = true` (changing email requires reconfirmation)

### Authentication Flow

1. **User registration**: email confirmation is required before sign-in. See [False sign-ups](#false-sign-ups).
2. **Sign-in**: secure session creation; optional remember-me cookie.
3. **Password recovery**: email-based reset link, valid for 6 hours. Accounts from the old site have no password, so
   their owners sign in for the first time [this way](database.md#the-users-from-the-old-site).
4. **Account locking**: `lockable` after repeated failed attempts.
5. **Sign-in counts**: Devise keeps the number of sign-ins and the time and IP address of the last two. Failed attempts
   only count towards the lock; there is no log of them.

### Two-step sign-in

Every user, admins included, can turn it on in the account settings. Nobody has to. The sign-in form then needs a code
from an authenticator app, or one of eight backup codes, each of which works once. A password reset does not sign such a
user in, so the code is asked for there too.

The app's key is stored encrypted, with keys made from `SECRET_KEY_BASE`. A new `SECRET_KEY_BASE` therefore makes it
unreadable. If someone loses both the app and the backup codes, turn it off on the server:

```bash
bin/rails db:disable_two_factor EMAIL=address
```

`db:dump_for_production` turns it off in the copy, because the live site has another key.

### Emails and their cost

Sign-up, password reset, confirmation and unlock send email. Each has a limit of 100 per day from all addresses
together, so a flood stops there. The limit also stops real users for the rest of that day.

The emails are sent in the background by `AccountMailJob`, so a mail server that is down gives the visitor no error
page. A temporary failure is tried eight times over about an hour. An email that still fails is listed with the failed
jobs; the person can ask for it again. The secret part of the link is kept out of the log, but it is in the queue
database until the email is sent, and stays there for a failed job.

### Protecting an account

- **Sign-up does not tell who has an account.** A registered address gets the same answer as a new one. Its owner gets
  an email instead: a new confirmation link if the account was never confirmed. Changing the address of an existing
  account, when signed in, still says that an address is taken.
- **Warnings.** The owner gets an email when the password changes, and at the old address when the email changes.
- **Deleting your account** needs your password.

### API keys

No API or MCP server is open. The keys are ready for when one is. An admin makes and revokes them under
**Admin → API keys**, each with a name saying what it is for. The key is shown once; the database holds only a hash of
it, its last four characters and when it was last used. A key reads, and cannot change anything.

To open something to programs, a controller includes `ApiKeyAuthentication`, calls `authenticate_api_key!` before its
actions, and serves only what that key may see. The program sends `Authorization: Bearer <key>`. A key stands for no
user, so start with published content, and add a rate limit of its own.

The health page has its own key, `HEALTH_CHECK_API_KEY` in `.env.local`, which is not one of these.

### Recorded errors

[Rails Error Dashboard](https://github.com/AnjanJ/rails_error_dashboard) records the app's errors. Admins read them
under **Admin → Errors** (`/admin/errors`); everyone else gets "403 Forbidden". The gem's own password login is not
used.

- **Storage:** its own database, `storage/recall_production_errors.sqlite3`. It is not in the deploy backup or in
  database copies. An error is deleted when it has not happened for 30 days.
- **Version:** every error has the number in `VERSION` and the deployed commit, which Kamal passes on as
  `KAMAL_VERSION`. The **Releases** page groups errors by that number.
- **Personal data:** the IP address, browser, page and the id of who was signed in. Passwords, tokens and email
  addresses are filtered with the app's `filter_parameters`. The privacy page tells users.
- **Nothing is sent out:** no notifications, issue trackers or AI services. Turning one on in
  `config/initializers/rails_error_dashboard.rb` sends error texts to that service.
- **Outside scripts:** its pages load charts and styles from jsdelivr and Google Fonts, with integrity checks. The
  content security policy allows that for these pages only.

### Closing sign-up

An admin can close and open sign-up on the admin page. While it is closed, the sign-up links are gone and the form
sends visitors to the sign-in page. It is open until someone closes it.

### Unconfirmed accounts

Accounts that are not confirmed within 31 days are deleted every night (`User.delete_unconfirmed`), unless they own a
pile or are admins.

### False sign-ups

Programs sign up on every open form. These measures stop most of them:

- **A hidden field.** People do not see `website` in the sign-up form, but programs fill it in and are refused
  (`Users::RegistrationsController`). The log line starts with `[SignUp] Refused`.
- **Limits.** 5 sign-ups per hour from one address, and 100 per day from all addresses together.
- **Confirmation by email.** An account that is not confirmed cannot sign in, has no public page and is not counted.

- **Cloudflare Turnstile**, when `TURNSTILE_SITE_KEY` and `TURNSTILE_SECRET_KEY` are set. It checks the browser,
  usually without a puzzle, and no email is sent unless Cloudflare accepts the visitor. If Cloudflare cannot be
  reached, sign-up is refused.

### Cloudflare Turnstile

Settings, all in `.env.local` beside the app (ignored by git, so the keys are never committed):

| Setting | What it is | Where it goes |
| --- | --- | --- |
| `TURNSTILE_SITE_KEY` | The widget's **Site Key**. Public: it is part of the sign-up page. | A plain setting on the server |
| `TURNSTILE_SECRET_KEY` | The widget's **Secret Key**. Keep it private. | A Kamal secret (`.kamal/secrets`) |

Turnstile is on only when **both** have a value. There is no switch on the admin page.

On the live site a token is accepted only if it was made by the sign-up form on `APP_HOST` or one of `ALLOWED_HOSTS`.
If sign-up is refused although the widget passes, check that these names match the address people use.

#### Turning on Turnstile

1. In the Cloudflare dashboard, open **Turnstile** and add a widget. Give it the site's name (the value of `APP_HOST`,
   and any names in `ALLOWED_HOSTS`) and choose the mode **Managed**.
2. Copy the two keys into `.env.local`:

   ```bash
   TURNSTILE_SITE_KEY=<site key>
   TURNSTILE_SECRET_KEY=<secret key>
   ```

3. Run `bin/kamal deploy`.
4. Open the sign-up page. The widget is above the button. Sign up once to check it.

#### Turning off Turnstile

1. In `.env.local`, empty both settings (or delete the two lines):

   ```bash
   TURNSTILE_SITE_KEY=
   TURNSTILE_SECRET_KEY=
   ```

2. Run `bin/kamal deploy`.

The widget, Cloudflare's script and the Turnstile text on the privacy page then disappear. The other measures above
stay. Do this if real people cannot sign up, for example while Cloudflare cannot be reached. To stop all sign-ups
instead, [close sign-up](#closing-sign-up).

#### Trying it on your own machine

The development server reads `.env.local` too, so the real keys are used there. Cloudflare then only accepts the
addresses listed for the widget. To develop without that, put Cloudflare's
[test keys](https://developers.cloudflare.com/turnstile/troubleshooting/testing/) (or two empty values, to turn it
off) in `.env.development.local` and restart the server. That file wins over `.env.local` on your machine, is ignored
by git and is never sent to the server. **Never put test keys in `.env.local`**: a deploy would send them to the live
site, where the "always passes" keys let every program through. The tests never read `.env.local`.

Recognising devices is not worth it: programs change it easily, and in the EU it needs consent.

## 🛡️ Authorization

### CanCanCan Abilities

Abilities live in `app/models/ability.rb`.

- **Admin** (`user.has_role?(:admin)`): `can :manage, :all`, admin access, health monitoring, background jobs, and import/export for all piles.
- **Signed-in user**:
  - read published categories, piles and cards (category type must be published)
  - create piles in publicly visible categories
  - manage own piles and cards in public categories, published or not
  - read own piles and cards regardless of publication
  - learn own piles
  - export published piles and own piles; import into own published piles in public categories
- **Guest**:
  - read published categories, piles and cards (category type must be published)
  - learn published piles
  - read feeds
  - export published piles
  - cannot import

The admin area is guarded by the **admin role**, not only the `users.admin` column. See [Import/Export Authorization](import-export-authorization.md) for the full export/import rules.

### Role-Based Permissions

| Role | Cards | Piles | Categories | Users | Admin |
|------|-------|-------|------------|-------|-------|
| **Guest** | Read (public) | Read/learn/export (public) | Read (public) | - | - |
| **User** | CRUD (own public), read own | CRUD (own public), read/learn/export own, create in public categories | Read (public) | Profile | - |
| **Admin** | Full | Full | Full | CRUD | Yes |

## 👥 User Roles

Roles are stored in `roles` and `user_roles`; `User#has_role?` compares case-insensitively with `unicode_lower`. `User#admin?` returns true for the `admin` column or the admin role, but authorization checks use the admin role.

## 🔒 Security Features

### Password Security

- **Hashing**: BCrypt with salt
- **Length**: 12–128 characters
- **Reset**: email-based reset token
- **Reconfirmation**: changing email requires confirmation

### Session & Request Security

- **Session cookies**: encrypted Rails session cookie
- **CSRF**: `protect_from_forgery with: :exception`
- **Parameter filtering**: passwords and tokens are filtered from logs
- **Rate limiting**: `RateLimited` uses Rails `rate_limit`; the limits are listed in the [Security Policy](../SECURITY.md#rate-limiting)
  - `config.x.rate_limiting` is off in test; `test/integration/rate_limiting_test.rb` turns it on with a memory store
  - throttled requests are logged by `config/initializers/rate_limit_logging.rb`


## 🏥 Health Endpoint Security

- `/up` is the unauthenticated Rails health check.
- `/health` returns detailed status: database, cache round-trip, Active Storage, Solid Queue and uptime. It answers `503` with `"status": "error"` when one of them fails.
- In production `/health` requires an `X-API-Key` header matching `HEALTH_CHECK_API_KEY`; with no key configured the endpoint returns `401`.

```bash
curl -H "X-API-Key: $HEALTH_CHECK_API_KEY" https://irecall.dk/health
```

## 🧪 Testing Security

```ruby
class AuthorizationIntegrationTest < ActionDispatch::IntegrationTest
  test "guests cannot edit another user's card" do
    get edit_category_pile_card_path(category, pile, card)
    assert_redirected_to new_user_session_path
  end
end
```

Relevant test files:

- `test/integration/authorization_integration_test.rb`
- `test/integration/security_test.rb`
- `test/integration/rate_limiting_test.rb`
- `test/unit/ability_test.rb`

## 🔄 Maintenance

```bash
# Check for security vulnerabilities
bundle exec bundler-audit --update
bundle exec brakeman --quiet --no-pager
./bin/importmap audit
```

### User Management

```ruby
# Grant the admin role (the admin area checks the role, not only the admin column)
admin_role = Role.find_or_create_by!(name: "admin", description: "Administrator")
user = User.find_by!(email: "admin@irecall.dk")
user.roles << admin_role unless user.has_role?(:admin)

# Correct an address that no longer works, without a confirmation email. Be sure who is asking.
user.skip_reconfirmation!
user.update!(email: "new@example.com")
```

`bin/rails db:set_password EMAIL=<address>` sets a password. It asks for it, so it ends up in no log or history.

## 📚 Related Documentation

- **[Main README](../README.md)** — application overview
- **[Testing Documentation](tests.md)** — test coverage and strategy
- **[Development Guide](../README.development.md)** — development setup
- **[Security Policy](../SECURITY.md)** — reporting and security practices

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 05:03 PM UTC*
