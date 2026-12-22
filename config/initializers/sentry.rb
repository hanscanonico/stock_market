# frozen_string_literal: true

if ENV["SENTRY_DSN"].present?
  Sentry.init do |config|
    config.dsn = ENV["SENTRY_DSN"]

    config.enabled_environments = %w[production]
    config.environment = Rails.env

    config.breadcrumbs_logger = [:active_support_logger, :http_logger]

    config.traces_sample_rate = 0.1

    config.send_default_pii = false

    config.release = ENV["GIT_COMMIT_SHA"].presence

    config.excluded_exceptions += %w[
      ActionController::RoutingError
      ActiveRecord::RecordNotFound
    ]
  end

  Rails.application.config.solid_queue.on_thread_error = ->(error) { Jobs::ThreadErrorReportService.call(error) }
end
