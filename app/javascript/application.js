import { Turbo } from "@hotwired/turbo-rails"
import "controllers"
import { announce } from "announce"

// Turbo refuses a second press until the answer comes. A disabled button would lose the keyboard's focus.
Turbo.config.forms.submitter = "aria-disabled"

// Turbo focuses the first autofocus element of a page it restores, long after a stream put it there.
document.addEventListener("turbo:before-cache", () => {
  document.querySelectorAll("[autofocus]").forEach((element) => element.removeAttribute("autofocus"))
})

// The page slides from a link to one of its places (03-layout.css). One that opens at a place is there at once.
document.addEventListener("click", ({ target }) => {
  document.documentElement.toggleAttribute("data-slides", target.closest("a[href^='#']") !== null)
})

// Turbo leaves an error page where the page before it was scrolled to.
document.addEventListener("turbo:render", () => {
  if (Turbo.navigator.currentVisit?.response?.statusCode >= 400) window.scrollTo({ top: 0, behavior: "instant" })
})

// Turbo's copy of a page is its body alone. After Back, <html> would keep the language of the page that was left.
document.addEventListener("turbo:render", () => {
  if (document.body.lang) document.documentElement.lang = document.body.lang
})

let { title } = document

// Screen readers read the title of a page that the browser opens, and nothing of one that Turbo puts in its place. The
// same page comes again after a form, a refresh, or Back from one of its own anchors.
document.addEventListener("turbo:render", () => {
  if (document.title === title || document.documentElement.hasAttribute("data-turbo-preview")) return

  title = document.title
  announce(title)
})

const AFTER_AN_ERROR = 60 * 1000

// An answer without the frame would only say "Content missing". A redirection, or an error in the frame that changes
// the address, takes the whole page instead. A frame that is kept from page to page stays empty, and asks again later.
document.addEventListener("turbo:frame-missing", (event) => {
  const { target, detail: { response, visit } } = event
  event.preventDefault()
  // Turbo's word for a frame of the page before.
  if (target === document.documentElement) return

  if (target.hasAttribute("data-turbo-permanent")) setTimeout(() => target.reload(), AFTER_AN_ERROR)
  // Not the response itself: a frame's answer comes without the layout.
  else if (response.redirected || target.dataset.turboAction === "advance") visit(response.url)
  else sayFailed("part_failed", target)
})

// Turbo says nothing of a form or a frame that gets no answer.
document.addEventListener("turbo:fetch-request-error", ({ target }) => {
  if (!navigator.onLine && target.matches("form, turbo-frame:not([data-turbo-permanent])")) sayFailed("offline", target)
})

// Once: the preview of a form asks again at every pause in the typing.
function sayFailed(message, { id }) {
  const toasts = document.getElementById("toast_container")
  if (toasts.querySelector(`[data-about="${id}"]`)) return

  toasts.replaceChildren(document.getElementById(message).content.cloneNode(true))
  toasts.firstElementChild.dataset.about = id
}

function takeBack(about) {
  document.querySelector(`#toast_container ${about}`)?.remove()
}

document.addEventListener("turbo:frame-load", ({ target }) => takeBack(`[data-about="${target.id}"]`))
window.addEventListener("online", () => takeBack("[data-about]"))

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
        // A visitor's lost connection, in the words of Chrome, Firefox and Safari. A script that can't load says more.
        ignoreErrors: [
          /^(TypeError: )?Failed to fetch$/,
          /^(TypeError: )?NetworkError when attempting to fetch resource\.$/,
          /^(TypeError: )?Load failed$/,
        ],
      })
    })
    .catch((e) => console.warn("Sentry failed to load", e))
}
