# frozen_string_literal: true

require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false

  config.eager_load = true

  config.consider_all_requests_local = false

  config.action_controller.perform_caching = true

  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # A first visit waits for one stylesheet instead of sixty. The task stylesheets:join writes it as the assets are compiled.
  config.x.joined_stylesheet = "site"
  config.assets.paths << Rails.root.join("tmp/stylesheets")

  config.active_storage.service = :local

  config.assume_ssl = true

  config.force_ssl = true

  config.log_tags = [:request_id]
  config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))

  # Change to "debug" to log everything (including potentially personally-identifiable information!)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  config.silence_healthcheck_path = "/up"

  config.active_support.report_deprecations = false

  config.cache_store = :solid_cache_store

  config.active_job.queue_adapter = :solid_queue

  config.action_mailer.default_url_options = { host: "vantage-ledger.com", protocol: "https" }

  config.action_mailer.delivery_method = :smtp
  config.action_mailer.smtp_settings = {
    port: 587,
    address: "smtp.resend.com",
    user_name: "resend",
    password: ENV.fetch("RESEND_API_KEY", nil),
    authentication: :plain
  }

  config.i18n.fallbacks = true

  config.active_record.dump_schema_after_migration = false

  config.active_record.attributes_for_inspect = [:id]

  config.hosts = ["vantage-ledger.com", "www.vantage-ledger.com"]

  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
