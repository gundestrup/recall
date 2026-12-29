---
name: recall-access
description: Use when changing sign-in, sign-up, roles, permissions or request security in the Recall Rails app — Devise, CanCanCan abilities, admin role, rate limiting (rate_limit), Content Security Policy, the health endpoint, or when adding any new controller action.
---

# Recall Access and Security

`docs/authentication.md` and `SECURITY.md` are canonical. For imports and exports, see `docs/import-export-authorization.md`.

## Adding a controller action

1. Decide who may use it: guest, signed-in user, owner, admin.
2. Add or reuse a rule in `app/models/ability.rb`.
3. Find nested records through their parent (`@category.piles.friendly.find`, `@pile.cards.friendly.find`), so an address with the wrong parent gives 404.
4. Call `authorize! :action, record` for one record, and `Model.accessible_by(current_ability)` for a list. Load cards and piles for display through `accessible_by` too, also for JSON and XML.
5. Test as guest, other user, owner and admin, for both an allowed and a refused case.
6. In views, show buttons with `can?(:update, record)`.

`ApplicationController` handles a refusal: guests go to sign-in, others to the front page, and JSON gets 403. Do not rescue `CanCan::AccessDenied` without a reason.

## Gotchas

### Abilities

- Ask about a **record**, not a class. `can?(:manage, Pile)` is true for every signed-in user, because they can manage some piles. To check for an admin, use `can?(:access, :admin)`.
- The admin area needs the admin **role**. `User#admin?` is also true for the old `users.admin` column, and `Ability` ignores that column.
- Owners manage their own piles and cards, published or not, as long as the category and its type are public. Only importing needs a published pile. In a category that is not public they can read, learn and export, but not change anything. Do not loosen this in passing.
- `User#last_admin?` protects the last admin from removal. Keep that check in anything that deletes users or changes roles.

### Devise

- Signing in uses email only. Accounts must be confirmed by email, so
  sign-up needs a working mail server.
- `Devise.paranoid` is on: reset, confirmation and unlock forms give
  the same answer for known and unknown emails, and lockable does not say
  "locked" on sign-in.
- Passwords are 12–128 characters; test users must use at least 12
  (`UiTestHelper::PASSWORD` is `password1234`).
- New sign-up or account fields must be permitted in
  `ApplicationController#configure_permitted_parameters`.
- Do not call `current_user` in code that runs before the CSRF check
  on sign-in, such as `LocaleSwitching`. It signs the user in early and
  makes the check fail. Use `request.env["warden"]&.user(:user)`.

### Accounts from the old site

- They are confirmed but have a blank password, so their owners must use "Forgot your password?". Keep that flow working: `test/integration/old_accounts_test.rb`.
- Devise mails are translated with `t(".…")`; the texts come from `devise-i18n`, and the few of our own are in `config/locales`. Inside `render layout: "devise/shared/auth_layout"`, write keys in full, because `.key` is looked up in the layout.

### Two-step sign-in

- Optional per user (`TwoFactorsController`). `User` uses `:two_factor_authenticatable`; never add `:database_authenticatable` beside it, or the code can be skipped.
- Backup codes are accepted in `User#validate_and_consume_otp!`, not by the gem's backup strategy, which counts ordinary sign-ins as failures.
- Anything that signs a user in without the sign-in form must refuse users with `otp_required_for_login`, as `Users::PasswordsController` does.

### Account safety

- `Users::RegistrationsController#respond_with` answers a taken address like a new one. Do not add an error or a
  different redirect that would reveal it.
- `destroy` there needs `current_password`.

### API keys

- `ApiKey` holds only a SHA-256 of the key. No controller includes `ApiKeyAuthentication`; opening one is a change to
  what is public, so ask first. It allows GET and HEAD only.
- Database copies empty `api_keys` (`ProductionCopy`, `DumpAnonymizer`).

### False sign-ups

- Turnstile (`app/services/turnstile.rb`) is on only when both keys are set. It fails closed, and runs before the site-wide limit. In production it also checks the token's `action` and `hostname` (`config.x.turnstile_hostnames`).
- Admins close and open sign-up (`SiteSetting`). Anything that links to the sign-up form must check `SiteSetting.allow_signups?`.
- `User.delete_unconfirmed` runs nightly. The privacy page (`app/views/info/privacy.html.erb`) tells what is stored and for how long: update it when that changes.
- The sign-up form has a hidden `website` field. Whoever fills it in is refused before the limits count. See `docs/authentication.md`.
- Public pages show only accounts with a confirmed email address (`User.confirmed`).

### Rate limiting

- Use `throttle to:, within:, name:` from the `RateLimited` concern, not `rate_limit` directly. It adds the shared store, the switch and the 429 page.
- Give each limit its own `name`; it is part of the counter key and the log line.
- Limits are off in tests. `test/integration/rate_limiting_test.rb` shows how to turn them on.

### Content Security Policy

- It is report-only: browsers report, but block nothing. Do not add inline scripts; the two inline importmap scripts are allowed by hash.
- Do not switch to a per-session nonce. Pages cached for guests have no session.

### Logs

- `ApplicationJob` logs its arguments, so never pass a password or token to a job.
- There is no log of sign-in attempts. Devise sends the only emails.

## Tests

`test/unit/ability_test.rb`, `test/integration/{authorization_integration,security,rate_limiting,sign_up_protection,old_accounts,last_admin,unpublished_content,content_security_policy}_test.rb`, `test/system/{access_control,auth_flow,devise_authentication}_test.rb`. Finish with `./bin/check-security`.

## Guardrails

- Never weaken authentication, authorization, rate limiting, CSP or audit logging to make a test pass.
- Never use real credentials in tests, seeds or examples.
- A new table must be listed in `lib/dump_anonymizer.rb`, or `db:dump_anonymized` stops. A new `users` column is cleared in the copy unless it is listed there. A new `users` column with a secret must be listed in `lib/production_copy.rb` too.
