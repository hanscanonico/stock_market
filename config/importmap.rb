# frozen_string_literal: true

# Pin npm packages by running ./bin/importmap

pin "application"
pin "announce"
pin "error_reports"
pin "chart_js_loader"
pin "chart_outage"
pin "chart_style"
pin "chart_calendar"
pin "chart_candles"
pin "chart_figures"
pin "chart_line_names"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# Self-hosted (vendor/javascript): cdn.jsdelivr.net is throttled/unreachable in
# mainland China, which blanked the chart and symbol search for visitors there.
# Pages that need these preload them themselves, with picker_library_preload_tag and chart_library_preload_tags.
pin "tom-select", preload: false # @2.7.0
pin "chart.js", preload: false # @4.6.4
pin "chartjs-plugin-zoom", preload: false # @3.0.2
# After the page, and only after consent.
pin "@sentry/browser", to: "sentry.js", preload: false # @11.29.0
pin "posthog-js", to: "posthog.js", preload: false # @1.467.13
pin_all_from "vendor/javascript/posthog", under: "posthog-js", to: "posthog", preload: false
