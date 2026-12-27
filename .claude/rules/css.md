---
paths:
  - "**/app/assets/stylesheets/**/*"
  - "**/app/views/**/*"
  - "**/lib/tasks/stylesheets.rake"
---

# CSS Architecture

## File Structure (Load Order)
CSS files in `app/assets/stylesheets/` are numbered for explicit load order.
Production serves them joined in that order (`lib/tasks/stylesheets.rake`), so each file must be complete on its own and `@import` can't be used.
The numbered core (`00`–`05`) is the shared design system, **vendored from
`~/Projets/rails_template`** — improve it here, then port the change back to
that repo (and vice versa). App-specific styles are never vendored.

| File | Purpose |
|------|---------|
| `00-tokens-brand.css` | Brand layer: colors, font stacks, wordmark — swap this file to rebrand |
| `00-tokens-structural.css` | Structural layer: type scale, spacing, radii, shadows, motion, component tokens |
| `01-buttons.css` | Button styles (base reset lives in `application.css`) |
| `02-forms.css` | Form elements (inputs, selects, buttons, labels) |
| `03-layout.css` | Layout utilities (containers, grid, flex, spacing) |
| `04-components.css` | Small reusable UI components (badges, alerts, spinners) |
| `05-typography.css` | Typography utilities (font sizes, weights, text transforms) |
| `app-tokens.css` | App-specific tokens: category colors, indicator pane height (not vendored). Indicator line and dot colours are chart data and live in `config/indicators.yml` |
| `tom-select.min.css` | Upstream Tom Select stylesheet, self-hosted instead of CDN-loaded — never edit; restyle via `tom-select-overrides.css` |
| `*.css` | Component-specific styles (navbar, assets, admin, etc.) |

## Utility Classes

**Layout (`03-layout.css`)**
- Containers: `.container`, `.container-narrow`, `.container-wide`
- Grid: `.grid`, `.grid-2`, `.grid-3`, `.grid-4`, `.grid-auto`
- Flex: `.flex`, `.flex-center`, `.flex-between`, `.flex-wrap`, `.flex-col`, `.inline-flex`
- Gap: `.gap-1` through `.gap-8`
- Spacing: `.m-0`–`.m-8`, `.mt-*`, `.mb-*`, `.ml-*`, `.mr-*`, `.mx-*`, `.my-*` (same for padding with `.p-*`)
- Display: `.hidden`, `.block`, `.inline-block`, `.hidden-mobile`, `.hidden-desktop`
- Text alignment: `.text-left`, `.text-center`, `.text-right`

**Typography (`05-typography.css`)**
- Sizes: `.text-xs`, `.text-sm`, `.text-base`, `.text-lg`, `.text-xl`, `.text-2xl`, `.text-3xl`, `.text-4xl`
- Weights: `.font-normal`, `.font-medium`, `.font-semibold`, `.font-bold`
- Line heights: `.leading-tight`, `.leading-normal`, `.leading-relaxed`
- Transforms: `.uppercase`, `.lowercase`, `.capitalize`, `.normal-case`
- Spacing: `.tracking-tight`, `.tracking-normal`, `.tracking-wide`
- Truncation: `.truncate`, `.line-clamp-2`, `.line-clamp-3`
- Colors: `.text-primary`, `.text-secondary`, `.text-muted`, `.text-success`, `.text-error`, `.text-warning`

**Components (`04-components.css`)**
- Card: `.card`
- Badges: `.badge`, `.badge-success`, `.badge-warning`, `.badge-error`, `.badge-info`
- Alerts: `.alert`, `.alert-success`, `.alert-warning`, `.alert-error`, `.alert-info`
- Dividers: `.divider`, `.divider-vertical`
- Code: `.code`, `.code-block`
- Loading: `.spinner`, `.progress-bar`
- Tooltips: `.tooltip`

## When to Use What

**Use utility classes for:**
- Common layout patterns (flex, grid, spacing)
- Typography adjustments
- Simple visual states (badges, alerts)
- One-off styling that doesn't warrant a component

**Keep component CSS for:**
- Complex, multi-element components (cards, tables, forms)
- Components with hover/focus/active states
- Responsive behavior specific to a component
- Domain-specific styling (stock charts, admin tables)

## Design Tokens
Always use CSS custom properties from the token files (`00-tokens-brand.css`, `00-tokens-structural.css`, `app-tokens.css`):
```css
/* Good */
color: var(--color-text-primary);
padding: var(--space-4);
border-radius: var(--radius-default);

/* Bad */
color: #333;
padding: 16px;
border-radius: 8px;
```
