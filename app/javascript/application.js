// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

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
