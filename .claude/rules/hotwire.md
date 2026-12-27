---
paths:
  - "**/app/views/**/*"
  - "**/app/javascript/**/*"
---

# Hotwire Architecture

## Decision Hierarchy
Always prefer the simplest tool that solves the problem:

**HTML → CSS → Turbo Drive → Turbo Frames → Turbo Streams → Stimulus → Custom JS**

Never jump to a complex solution when a simpler one works.

## Turbo Drive
- Automatically converts link clicks and form submissions into AJAX requests — zero config needed
- Provides SPA-like speed for free; rely on it by default

## Turbo Frames
Use for **isolated, self-contained** page regions:
- Inline edit forms, comment forms, modal triggers
- Lazy loading sections: `<turbo-frame id="..." loading="lazy" src="...">`
- Each frame should map to its own resourceful controller action
- Frames degrade gracefully (full page load without JS)

```erb
<%# Lazy-loaded frame %>
<turbo-frame id="stats" loading="lazy" src="<%= stats_path %>">
  <p>Loading...</p>
</turbo-frame>
```

## Turbo Streams
Use when **multiple page regions** need simultaneous updates, or for **real-time** via ActionCable:

```ruby
# HTTP response (after form submit)
respond_to do |format|
  format.turbo_stream
  format.html { redirect_to @record }
end
```

```erb
<%# app/views/records/create.turbo_stream.erb %>
<%= turbo_stream.append "records", @record %>
<%= turbo_stream.replace "flash", partial: "shared/flash" %>
```

**ActionCable broadcasts** (real-time, multi-user):
```ruby
# Model
after_create_commit -> { broadcast_append_to "feed" }

# Or with Turbo 8 morphing
broadcasts_refreshes
```

```erb
<%# View %>
<%= turbo_stream_from "feed" %>
```

## Turbo 8 Morphing (Rails 8+)
- `broadcasts_refreshes` on model triggers automatic morph on create/update/destroy
- Use `data-turbo-permanent` on elements that should not be re-rendered (dropdowns, open forms)
- After morphing, Stimulus controllers may lose state — reconnect with `data-action="turbo:morph@window->controller#connect"`
- Not ideal for search filters, query-param-driven pages, or infinite scroll — use Frames/Streams there

## Stimulus
Use Stimulus only for **client-side behavior** that doesn't need a server round-trip:
- Integrating third-party JS libraries (datepickers, charts, tooltips)
- Small DOM interactions: character counters, toggling classes, clipboard copy
- Wiring Turbo components together (triggering a frame refresh on a timer or input event)
- Use lifecycle callbacks (`connect`, `disconnect`, `targetConnected`) to initialize/teardown libs
- On Back and Forward, Turbo shows a copy of the page as it was left and runs `connect()` on it. A controller that changes the page (text, `hidden`, `open`, a library's markup) sets it right in `connect()`, and keeps the choices the visitor made in its fields. A frame that advances the history copies the page before `turbo:before-cache`, so that event is too late. Cover it with `page.go_back` in the system spec

**Stimulus controllers must stay small and focused** — one responsibility per controller.

```js
// Good: focused, reusable
export default class extends Controller {
  static targets = ["count"]
  update() { this.countTarget.textContent = this.inputTarget.value.length }
}
```

## Anti-Patterns to Avoid

| Anti-Pattern | Why Bad | Do Instead |
|---|---|---|
| **Turbo Stream soup** | Many streams in one response → race conditions, hard to maintain | Use a single `redirect_to` + morph refresh, or one Turbo Frame |
| **Stimulus for templating** | Building HTML strings in JS breaks server-rendering model | Use Turbo Frames with a real controller action |
| **innerHTML in Stimulus** | Bypasses Turbo's DOM management, causes bugs with reconnection | Use `textContent`, `classList`, or `insertAdjacentHTML` carefully |
| **Inline scripts, `onclick`, `javascript:` links** | The content security policy stops them on a full page load (`docs/adr/0038-scripts-need-the-pages-nonce.md`) | A Stimulus controller |
| **Client-side validation only** | Server validation is always required anyway | Add a Turbo Frame round-trip for validation feedback |
| **Hall-monitor Stimulus controllers** | God controllers watching the whole page break reusability | Keep controllers scoped to their element |
| **Skipping Turbo Drive for SPA feel** | Turbo Drive already gives you that for free | Let it work; only opt-out with `data-turbo="false"` when needed |

## Combining Tools
Complex features often combine tools:
- **Search/filter**: form submits via Turbo Frame (`data-turbo-frame="results"`) — no Stimulus needed
- **Modals**: Turbo Frame as overlay + Stimulus to close on backdrop click
- **Live notifications**: ActionCable broadcast → `turbo_stream.append` to notification list
- **Inline edit**: Turbo Frame wrapping both display and form views
