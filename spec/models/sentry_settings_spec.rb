# frozen_string_literal: true

require "rails_helper"

RSpec.describe SentrySettings do
  def report_from(environment)
    Sentry.init do |config|
      config.dsn = "https://key@sentry.invalid/1"
      config.enabled_environments = [environment]
      config.release = "abc123"
      config.transport.transport_class = Sentry::DummyTransport
      config.background_worker_threads = 0
    end
  end

  after { Sentry.close if Sentry.initialized? }

  it "has the browser report its errors where the server reports its own", :aggregate_failures do
    report_from("test")

    expect(described_class.browser_dsn).to eq("https://key@sentry.invalid/1")
    expect(described_class.release).to eq("abc123")
  end

  it "has it report none elsewhere", :aggregate_failures do
    expect(described_class.browser_dsn).to be_nil

    report_from("production")
    expect(described_class.browser_dsn).to be_nil
  end
end
