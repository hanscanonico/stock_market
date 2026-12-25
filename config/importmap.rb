# frozen_string_literal: true

# Pin npm packages by running ./bin/importmap

pin "application"
pin "chart_js_loader"
pin "chart_style"
pin "chart_calendar"
pin "chart_candles"
pin "chart_figures"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# Self-hosted (vendor/javascript): cdn.jsdelivr.net is throttled/unreachable in
# mainland China, which blanked the chart and symbol search for visitors there.
pin "tom-select" # @2.7.0
# Pages that draw a chart preload these two themselves, with chart_library_preload_tags.
pin "chart.js", preload: false # @4.6.3
pin "chartjs-plugin-zoom", preload: false # @3.0.2
pin "@sentry/browser", to: "https://cdn.jsdelivr.net/npm/@sentry/browser@8.55.2/+esm"
pin "posthog-js", to: "https://cdn.jsdelivr.net/npm/posthog-js@1/+esm", preload: false # only after consent
