# 0038 — A script runs only if the page says so

- Status: Accepted
- Date: 2026-12-27

## Context

The content security policy was report-only and nothing collected its reports, so it protected nobody. It could not be
switched on either: its nonce was the session's id, which a first visit doesn't have, and it allowed any script served
over https, which is what an attacker would use.

## Decision

- **The policy is enforced everywhere**, tests and development included, so that the browser specs run under it.
- **`script-src` holds a random nonce, new for each response, and `'strict-dynamic'`.** A script runs if it carries the
  nonce, or if a script that already runs loads it. That covers the import map, Sentry, PostHog and Google's tag without
  a list of hosts. A list would have to hold jsDelivr, which serves every package of npm, an attacker's too.
- **`base-uri 'none'`**, since another base address would send the import map's relative paths elsewhere.
- **Styles keep `'unsafe-inline'`**: views use `style` attributes.
- **No `form-action`**: browsers also apply it to the redirect after a form, and ours lead to Stripe, to Google and to
  the AI assistants that sign in.

## Consequences

- An inline script needs `nonce: content_security_policy_nonce` and belongs in the `<head>`, like `shared/_theme`. In
  the body, it wouldn't run after a Turbo visit: the browser keeps the nonce of the first page it loaded.
- An `onclick` attribute or a `javascript:` link does nothing: use a Stimulus controller.
- Flipper's pages send their own policy, which Rails leaves alone.
