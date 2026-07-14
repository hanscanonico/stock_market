# frozen_string_literal: true

# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "@rails/actioncable", to: "actioncable.esm.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# These libraries are self-hosted (vendor/javascript) rather than loaded from a
# CDN: cdn.jsdelivr.net is throttled/unreachable in mainland China (ICP license
# revoked Dec 2021), which left visitors there with a blank price chart and a
# broken symbol-search dropdown.
pin "tom-select" # @2.3.1
pin "chart.js" # @4.4.0
pin "hammerjs" # @2.0.8
pin "chartjs-plugin-zoom" # @2.0.1
pin "@sentry/browser", to: "https://cdn.jsdelivr.net/npm/@sentry/browser@8.55.2/+esm"
pin "posthog-js", to: "https://cdn.jsdelivr.net/npm/posthog-js@1/+esm"
