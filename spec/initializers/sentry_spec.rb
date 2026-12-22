# frozen_string_literal: true

require "rails_helper"

RSpec.describe "config/initializers/sentry.rb" do
  let(:solid_queue_config) { Rails.application.config.solid_queue }
  let(:events) { Sentry.get_current_client.transport.events.grep(Sentry::ErrorEvent) }
  let(:thread_error) do
    raise ActiveRecord::ConnectionNotEstablished, "queue database unreachable"
  rescue ActiveRecord::ConnectionNotEstablished => e
    e
  end

  around do |example|
    default_handler = solid_queue_config.on_thread_error
    example.run
  ensure
    Sentry.close if Sentry.initialized?
    solid_queue_config.on_thread_error = default_handler
  end

  before do
    Jobs::ThreadErrorReportService::REPORTED_AT.clear
    stub_const("ENV", ENV.to_h.merge("SENTRY_DSN" => "http://public@sentry.invalid/1"))
    allow(Sentry).to receive(:init).and_wrap_original do |init, &configure|
      init.call do |config|
        configure.call(config)
        config.enabled_environments = [Rails.env]
        config.transport.transport_class = Sentry::DummyTransport
        config.background_worker_threads = 0
      end
    end
    load Rails.root.join("config/initializers/sentry.rb")
  end

  it "sends a Solid Queue thread error to Sentry" do
    solid_queue_config.on_thread_error.call(thread_error)

    expect(events.size).to eq(1)
    expect(events.first.exception.values.last.type).to eq("ActiveRecord::ConnectionNotEstablished")
  end

  it "keeps Sentry off Rails.error, which repeats request errors the middleware already sent" do
    expect(Sentry.configuration.rails.register_error_subscriber).to be(false)
  end
end
