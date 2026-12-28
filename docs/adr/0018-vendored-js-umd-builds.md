# 0018 — Front-end libraries are vendored as self-contained builds

- Status: Accepted
- Date: 2026-12-20, Sentry and PostHog added 2026-12-28

## Context

Chart.js, chartjs-plugin-zoom and Tom Select are served from `vendor/javascript/` through the
import map, with no CDN at runtime. Their ESM builds don't bundle their dependencies.
`bin/importmap pin --download` fetches ESM builds from JSPM, and the chart breaks without an
error. Tom Select's `dist/esm/` entry only re-exports `./tom-select.js` and `./plugins/*`.
jsdelivr's bundled `+esm` build points `@orchidjs/*` back at CDN URLs. Both reach the network at
runtime, which is the failure vendoring exists to prevent.

Sentry and PostHog stayed on jsdelivr. PostHog was pinned as `posthog-js@1`, so each new release
reached our visitors the same day, without anyone here seeing it.

## Decision

Vendor every library as one file that needs no other:

- the UMD/global build of the three above: `window.Chart`, `window.TomSelect`, and a zoom plugin that
  registers itself against Chart;
- Sentry's own bundle for a `<script>` tag. It isn't in the npm package, whose build is in many files,
  and declares a global variable, so `error_reports.js` adds a script instead of importing it;
- PostHog's `dist/module.js`, an ES module that imports nothing, and the parts it would ask its own
  server for: session recording, web vitals, dead clicks and surveys. `cookie_consent_controller.js`
  gives it our address for each.

`package.json` pins the versions. `bin/vendor_js sync` downloads each pinned version into place, and
`bin/vendor_js check` fails when a vendored file differs from its pin. Once a month, Dependabot bumps the
pins to releases that are at least a week old, and `vendor-sync.yml` adds their files to its pull request.

## Consequences

Never re-pin these libraries with `bin/importmap pin --download`. A new library joins `SOURCES` in
`bin/vendor_js` with the dist path of a build that bundles its own dependencies, or its whole address.

We vendor the parts that our PostHog project uses. PostHog skips one that is missing, and says so in the
browser's console: a product switched on there may need its file in `SOURCES`. The toolbar isn't in the
package, so it can't be opened on the site.

PostHog can also check its parts against hashes instead (`require_subresource_integrity`). It has none
for the recorder that our project uses: recordings would stop.
