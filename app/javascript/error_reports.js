const setting = (name) => document.querySelector(`meta[name="sentry-${name}"]`)?.content
const UNWANTED = ["BrowserSession", "CultureContext"]

// An error page is also shown to the browsers that allow_browser refuses, some without import.meta.resolve.
if (setting("dsn") && import.meta.resolve) {
  // Not an import: Sentry's bundle declares a global variable, which a module would keep to itself.
  const script = document.createElement("script")
  script.src = import.meta.resolve("@sentry/browser")
  script.addEventListener("load", report)
  script.addEventListener("error", () => console.warn("Sentry failed to load"))
  document.head.append(script)
}

function report() {
  window.Sentry.init({
    dsn: setting("dsn"),
    release: setting("release"),
    // Sentry would otherwise keep the visitor's IP address and time zone, and count every visit.
    dataCollection: { userInfo: false },
    integrations: (defaults) => defaults.filter(({ name }) => !UNWANTED.includes(name)),
    // Or Sentry would add the address to the messages below, which would no longer match.
    enhanceFetchErrorMessages: false,
    // A visitor's lost connection, in the words of Chrome, Firefox and Safari. A script that can't load says more.
    ignoreErrors: [
      /^(TypeError: )?Failed to fetch$/,
      /^(TypeError: )?NetworkError when attempting to fetch resource\.$/,
      /^(TypeError: )?Load failed$/,
    ],
  })
}
