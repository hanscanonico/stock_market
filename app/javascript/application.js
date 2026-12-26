import { Turbo } from "@hotwired/turbo-rails"
import "controllers"

// Turbo refuses a second press until the answer comes. A disabled button would lose the keyboard's focus.
Turbo.config.forms.submitter = "aria-disabled"

// Turbo focuses the first autofocus element of a page it restores, long after a stream put it there.
document.addEventListener("turbo:before-cache", () => {
  document.querySelectorAll("[autofocus]").forEach((element) => element.removeAttribute("autofocus"))
})

// Turbo leaves an error page where the page before it was scrolled to.
document.addEventListener("turbo:render", () => {
  if (Turbo.navigator.currentVisit?.response?.statusCode >= 400) window.scrollTo({ top: 0, behavior: "instant" })
})

// Turbo's copy of a page is its body alone. After Back, <html> would keep the language of the page that was left.
document.addEventListener("turbo:render", () => {
  if (document.body.lang) document.documentElement.lang = document.body.lang
})

const AFTER_AN_ERROR = 60 * 1000
const TOO_MANY_REQUESTS = 429

// An answer without the frame would only say "Content missing". A redirection, or an error in the frame that changes
// the address, takes the whole page instead. A frame that is kept from page to page stays empty, and asks again later.
document.addEventListener("turbo:frame-missing", (event) => {
  const { target, detail: { response, visit } } = event
  const kept = target.hasAttribute("data-turbo-permanent")
  const wholePage = response.redirected || target.dataset.turboAction === "advance"
  if (kept || wholePage || response.status === TOO_MANY_REQUESTS) event.preventDefault()

  if (kept) setTimeout(() => target.reload(), AFTER_AN_ERROR)
  // Not the response itself: a frame's answer comes without the layout.
  else if (wholePage) visit(response.url)
})

// Turbo's copy of a frame, made as an answer replaces it, has what was typed in its form for that answer. Once back, the
// form says again what the page is about.
document.addEventListener("turbo:before-frame-render", ({ target }) => {
  target.querySelectorAll("form").forEach((form) => { form.dataset.answered = "" })
})
document.addEventListener("turbo:before-render", ({ detail: { newBody } }) => {
  newBody.querySelectorAll("form[data-answered]").forEach((form) => {
    form.reset()
    delete form.dataset.answered
  })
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
