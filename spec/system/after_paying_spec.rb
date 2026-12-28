# frozen_string_literal: true

require "rails_helper"

RSpec.describe "After paying", :js do
  let(:user) { create(:user) }

  before { login_as(user, scope: :user) }

  context "with a payment that Stripe has yet to tell us of" do
    it "looks again until Pro is on, and says so without a reload", :aggregate_failures do
      visit success_subscription_path
      page.execute_script("window.sameVisit = true")
      expect(page).to have_css("#payment", text: "Your payment is being processed.")
      expect(page).to have_css("#payment[complete]", text: "Your payment is being processed.", wait: 10)

      user.update!(plan: :pro)

      expect(page).to have_css("#payment", text: "Welcome to Pro!", wait: 10)
      expect(page).to have_no_text("being processed")
      expect(page).to have_css("[role=status][data-announcer-target]", text: "Welcome to Pro!", visible: :all)
      expect(page.evaluate_script("window.sameVisit")).to be(true)
    end
  end
end
