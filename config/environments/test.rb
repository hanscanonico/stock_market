# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = false

  config.eager_load = ENV["CI"].present?

  config.public_file_server.headers = { "cache-control" => "public, max-age=3600" }

  # Answer errors as production does: Rails' debug page takes over ten times longer to build than ours.
  config.consider_all_requests_local = false
  config.cache_store = :null_store

  config.action_dispatch.show_exceptions = :rescuable

  config.action_controller.allow_forgery_protection = false

  config.action_mailer.delivery_method = :test

  config.action_mailer.default_url_options = { host: "example.com" }

  config.logger = ActiveSupport::Logger.new(
    config.paths["log"].first,
    2,                    # Keep 2 old log files
    5 * 1024 * 1024       # Rotate when file reaches 5MB
  )
  # RAILS_LOG_LEVEL=debug adds each query and rendered partial, for an eighth more work.
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  config.active_support.deprecation = :stderr

  config.action_controller.raise_on_missing_callback_actions = true

  config.x.signup_minimum_fill_seconds = 0
end
