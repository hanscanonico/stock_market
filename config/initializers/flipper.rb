# frozen_string_literal: true

# Feature flags (ADR 0011). Flags are read in jobs, not requests, so requests don't preload them.
Rails.application.configure do
  config.flipper.preload = false
end

Flipper::UI.configure do |config|
  config.application_href = "/admin"
  config.fun = false
  config.cloud_recommendation = false
  # A browser fetch to flippercloud.io on every page.
  config.version_check_enabled = false
  # Code adds the features it reads, by migration.
  config.feature_creation_enabled = false
  config.confirm_fully_enable = true
end
