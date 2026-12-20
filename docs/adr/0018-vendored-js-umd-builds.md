# 0018 — Front-end libraries are vendored as their self-contained UMD builds

- Status: Accepted
- Date: 2026-12-20

## Context

Chart.js, chartjs-plugin-zoom and Tom Select are served from `vendor/javascript/` through the
import map, with no CDN at runtime. Their ESM builds don't bundle their dependencies.
`bin/importmap pin --download` fetches ESM builds from JSPM, and the chart breaks without an
error. Tom Select's `dist/esm/` entry only re-exports `./tom-select.js` and `./plugins/*`.
jsdelivr's bundled `+esm` build points `@orchidjs/*` back at CDN URLs. Both reach the network at
runtime, which is the failure vendoring exists to prevent.

## Decision

Vendor every library as its UMD/global build: `window.Chart`, `window.TomSelect`, and a zoom
plugin that registers itself against Chart. `package.json` pins the versions, and Dependabot bumps
them there. `bin/vendor_js sync` downloads each pinned version from jsdelivr into place, and
`bin/vendor_js check` fails when a vendored file differs from its pin.

## Consequences

Never re-pin these libraries with `bin/importmap pin --download`. A new library joins `SOURCES` in
`bin/vendor_js` with the dist path of a build that bundles its own dependencies.
