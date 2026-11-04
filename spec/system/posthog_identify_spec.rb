# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostHog identify", type: :system, js: true do
  fake_posthog = <<~JS
    window.__posthogIdentified = []
    export default {
      init() {},
      capture() {},
      identify(id, properties) { window.__posthogIdentified.push({ id, properties }) }
    }
  JS

  around do |example|
    importmap = Rails.application.importmap
    real_pin = importmap.packages.fetch("posthog-js").path
    ENV["POSTHOG_KEY"] = "phc_test"
    importmap.pin "posthog-js", to: "data:text/javascript,#{ERB::Util.url_encode(fake_posthog)}"
    example.run
  ensure
    ENV.delete("POSTHOG_KEY")
    importmap.pin "posthog-js", to: real_pin
  end

  before { driven_by(:selenium_chrome_headless) }

  def identified_with_consent_as(user)
    login_as(user, scope: :user)
    visit root_path
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
    visit root_path
    page.document.synchronize do
      identified = page.evaluate_script("window.__posthogIdentified || []")
      raise Capybara::ExpectationNotMet, "not identified" if identified.empty?

      return identified.last
    end
  end

  context "with an admin" do
    it "tags their person as internal, which the test-account filter excludes" do
      admin = create(:user, role: :admin)

      expect(identified_with_consent_as(admin))
        .to eq("id" => admin.id.to_s, "properties" => { "$internal_or_test_user" => true })
    end
  end

  context "with a user" do
    it "marks their person as not internal" do
      user = create(:user)

      expect(identified_with_consent_as(user))
        .to eq("id" => user.id.to_s, "properties" => { "$internal_or_test_user" => false })
    end
  end
end
