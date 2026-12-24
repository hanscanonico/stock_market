# frozen_string_literal: true

require "rails_helper"

RSpec.describe SilentSentryHub, type: :request do
  context "with Sentry.initialized? stubbed as true and no client" do
    before { allow(Sentry).to receive(:initialized?).and_return(true) }

    it "lets the server answer a signed-in visitor in another thread" do
      sign_in create(:user)

      expect(Thread.new { get(watchlist_path) }.value).to eq(200)
    end

    it "sends nothing" do
      expect(Sentry.capture_exception(StandardError.new("late request"))).to be_nil
    end
  end

  context "with a client" do
    around do |example|
      example.run
    ensure
      Sentry.close
    end

    it "gives another thread the client's hub" do
      Sentry.init do |config|
        config.dsn = "http://public@sentry.invalid/1"
        config.transport.transport_class = Sentry::DummyTransport
      end

      expect(Thread.new { Sentry.get_current_client }.value).to be(Sentry.get_main_hub.current_client)
    end
  end

  context "without a stub" do
    it "leaves Sentry without a hub" do
      expect(Sentry.get_current_hub).to be_nil
    end
  end
end
