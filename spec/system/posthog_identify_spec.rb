# frozen_string_literal: true

require "rails_helper"

RSpec.describe "PostHog identify", :js do
  fake_posthog = <<~JS
    window.__posthogIdentified = []
    export default {
      config: {},
      init() {},
      capture() {},
      identify(id, properties) { window.__posthogIdentified.push({ id, properties }) }
    }
  JS

  include_context "with posthog-js replaced", fake_posthog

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
        .to eq("id" => admin.id.to_s, "properties" => { "$internal_or_test_user" => true, "name" => "Internal #{admin.id}" })
    end
  end

  context "with a user" do
    it "names their person as a real user" do
      user = create(:user)

      expect(identified_with_consent_as(user))
        .to eq("id" => user.id.to_s,
               "properties" => { "$internal_or_test_user" => false, "name" => "User #{user.id}" })
    end
  end
end
