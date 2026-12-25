# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Deleting an account", :js do
  before do
    login_as(user, scope: :user)
    accept_cookie_consent
    visit edit_user_registration_path
  end

  context "without a subscription" do
    let(:user) { create(:user) }

    it "is done once the question is answered with yes", :aggregate_failures do
      accept_confirm("Are you sure you want to delete your account?") { click_button "Delete my account" }

      expect(page).to have_text("Your account has been successfully cancelled.")
      expect(User.exists?(user.id)).to be(false)
    end
  end

  context "with a subscription that renews" do
    let(:user) { create(:user, :with_stripe) }

    it "leads to the billing page first", :aggregate_failures do
      within(".danger-zone") { expect(page).to have_button("Manage billing") }
      expect(page).to have_no_button("Delete my account")
    end
  end
end
