# frozen_string_literal: true

require_relative "boot"

require "rails"
# In place of rails/all, which also opens the public routes of Active Storage, Action Mailbox and Action Text.
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "action_mailer/railtie"
require "active_job/railtie"
require "action_cable/engine"

Bundler.require(*Rails.groups)

module StockMarket
  class Application < Rails::Application
    config.load_defaults 8.1
    # Without autocomplete="off", Firefox puts its old values back in hidden fields: bugzilla.mozilla.org/520561
    config.action_view.remove_hidden_field_autocomplete = false

    config.autoload_lib(ignore: %w[assets tasks rubocop linters])

    # Use SQL schema format to preserve database VIEWs
    config.active_record.schema_format = :sql

    config.i18n.default_locale = :en
    config.i18n.available_locales = [:en, :fr]

    # Rails adds the policy further in than where it catches errors, so their pages need it added here.
    config.exceptions_app = ActionDispatch::ContentSecurityPolicy::Middleware.new(->(env) { ErrorPages.call(env) })

    # ApplicationFormBuilder marks the fields that are refused. Rails would wrap them, and their labels, in a div.
    config.action_view.field_error_proc = ->(field, _) { field }
    config.active_model.i18n_customize_full_message = true

    config.action_mailer.deliver_later_queue_name = :notifications

    # A human needs a few seconds to fill email + two passwords; scripted signups post instantly.
    config.x.signup_minimum_fill_seconds = 3

    config.solid_queue.connects_to = { database: { writing: :queue, reading: :queue } }
  end
end
