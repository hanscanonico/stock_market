# 0038 — The content security policy is enforced, with a new nonce for each page

- Status: Accepted
- Date: 2026-12-27

## Context

The content security policy was report-only and nothing collected its reports, so it protected nobody. It could not be
switched on either: its nonce was the session's id, which a first visit doesn't have, and it allowed any script served
over https, which is what an attacker would use.

## Decision

- **The policy is enforced everywhere**, tests and development included, so that the browser specs run under it.
- **`script-src` holds a random nonce, new for each response, for the scripts written in a page.** Script files run from
  our own address, which has the libraries of others too (ADR 0018), and from the path of Google's tag. No other host is
  allowed: one like jsDelivr serves every package of npm, an attacker's too.
- **No `'strict-dynamic'`**, which was the first choice. It spares the list of paths, but refuses the script that
  Cloudflare adds to a page to show the email addresses it has hidden there: people read "[email protected]" instead.
- **Everything else comes from our own address, and data goes to the trackers alone** (2026-12-28; any https address was
  allowed at first). An injected style or image can no longer send what it reads in the page to somebody else's server.
  PostHog's and Sentry's hosts come from their settings, Google's from
  [its guide](https://developers.google.com/tag-platform/security/guides/csp), without those of its advertising. For
  images, only the tag's own host is there: the analytics host takes data in the address of an image, for anybody's
  account, and the tag only sends one if `fetch` fails.
- **No `csp_meta_tag`.** Turbo reads the nonce there and gives it to every script in the HTML that it adds to a page, an
  injected one too.
- **Error pages have the policy too.** Rails adds it further in than where it catches errors, so `exceptions_app` is
  wrapped in the same middleware.
- **`base-uri 'none'`**, since another base address would send the import map's relative paths elsewhere.
- **Styles keep `'unsafe-inline'`**: views use `style` attributes.
- **No `form-action`**: browsers also apply it to the redirect after a form, and ours lead to Stripe, to Google and to
  the AI assistants that sign in.

## Consequences

- An inline script needs `nonce: content_security_policy_nonce`, and only runs in a page that the browser loads in full:
  none runs in what Turbo draws. Use a Stimulus controller.
- The policy backs up the escaping of what users type and never replaces it.
- An `onclick` attribute or a `javascript:` link does nothing: use a Stimulus controller.
- Flipper's pages send their own policy, which Rails leaves alone. Doorkeeper's `form_post` page has a script without a
  nonce, so `oauth/authorizations/form_post` replaces it.
- A script from another host needs its path here, and an image, a font or a data call its host. The browser's console
  shows what is blocked. Advertising features in Google Analytics would need the hosts left out above.
