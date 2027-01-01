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
    # Knowing the release, Sentry would also count every request.
    config.auto_session_tracking = false

    # The address of a request to a push service is a device's own (ADR 0033).
    config.before_breadcrumb = lambda do |breadcrumb, _hint|
      next if breadcrumb.data[:url].to_s.match?(PushSubscription::ADDRESS)

      breadcrumb.data.delete(:path) if PrivatePath.match?(breadcrumb.data[:path])
      breadcrumb
    end
    config.before_send_transaction = lambda do |transaction, _hint|
      transaction.spans.reject! { |span| span.dig(:data, "url").to_s.match?(PushSubscription::ADDRESS) }
      PrivatePath.hide(transaction.request)
      transaction
    end
    config.before_send = ->(event, _hint) { event.tap { PrivatePath.hide(it.request) } }

    config.excluded_exceptions += %w[
      ActionController::RoutingError
      ActiveRecord::RecordNotFound
    ]
  end

  Rails.application.config.solid_queue.on_thread_error = ->(error) { Jobs::ThreadErrorReportService.call(error) }
end
