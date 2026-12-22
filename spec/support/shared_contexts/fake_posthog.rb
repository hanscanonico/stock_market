# frozen_string_literal: true

RSpec.shared_context "with posthog-js replaced" do |fake_module_source|
  around do |example|
    importmap = Rails.application.importmap
    real_pin = importmap.packages.fetch("posthog-js")
    ENV["POSTHOG_KEY"] = "phc_test"
    importmap.pin "posthog-js", to: "data:text/javascript,#{ERB::Util.url_encode(fake_module_source)}", preload: false
    example.run
  ensure
    ENV.delete("POSTHOG_KEY")
    importmap.pin "posthog-js", to: real_pin.path, preload: real_pin.preload
  end
end
