import { Turbo } from "@hotwired/turbo-rails"
import "controllers"

// Turbo refuses a second press until the answer comes. A disabled button would lose the keyboard's focus.
Turbo.config.forms.submitter = "aria-disabled"

// Turbo focuses the first autofocus element of a page it restores, long after a stream put it there.
document.addEventListener("turbo:before-cache", () => {
  document.querySelectorAll("[autofocus]").forEach((element) => element.removeAttribute("autofocus"))
})

// Turbo's copy of a page is its body alone. After Back, <html> would keep the language of the page that was left.
document.addEventListener("turbo:render", () => {
  if (document.body.lang) document.documentElement.lang = document.body.lang
})

const AFTER_AN_ERROR = 60 * 1000

// A frame redirected to another page, such as sign-in, would only say "Content missing". An error stays in its frame,
// but in one that is kept from page to page: it stays empty, and asks again later.
document.addEventListener("turbo:frame-missing", (event) => {
  const { target, detail: { response, visit } } = event
  const kept = target.hasAttribute("data-turbo-permanent")
  if (!response.redirected && !kept) return

  event.preventDefault()
  if (kept) return setTimeout(() => target.reload(), AFTER_AN_ERROR)

  // Not the response itself: a frame's answer comes without the layout.
  visit(response.url)
})

// Turbo files its copy of a page under the address of the last page it drew in full. What a frame shows at later
// addresses would replace the first page's copy, and come back with Back.
document.addEventListener("turbo:frame-render", ({ target }) => {
  if (target.dataset.turboAction === "advance") Turbo.cache.exemptPageFromCache()
})

// A frame's answer has no stylesheet in its head: once a frame has changed the address, Turbo takes the page for one it
// must reload, and leaves every later page at the scroll position of the one before.
document.addEventListener("turbo:load", () => { Turbo.session.view.forceReloaded = false })

const dsn = document.querySelector('meta[name="sentry-dsn"]')?.content
const env = document.querySelector('meta[name="sentry-environment"]')?.content
if (dsn && env === "production") {
  // Dynamic import so a blocked CDN fetch can't abort the module graph (Turbo/Stimulus).
  import("@sentry/browser")
    .then((Sentry) => {
      Sentry.init({
        dsn,
        environment: env,
        release: document.querySelector('meta[name="sentry-release"]')?.content || undefined,
        tracesSampleRate: 0.1,
      })
    })
    .catch((e) => console.warn("Sentry failed to load", e))
}
