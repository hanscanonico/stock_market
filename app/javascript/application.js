// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "chart.js"
import * as Sentry from "@sentry/browser"

const dsn = document.querySelector('meta[name="sentry-dsn"]')?.content
const env = document.querySelector('meta[name="sentry-environment"]')?.content
if (dsn && env === "production") {
  Sentry.init({
    dsn,
    environment: env,
    release: document.querySelector('meta[name="sentry-release"]')?.content || undefined,
    tracesSampleRate: 0.1,
  })
}
