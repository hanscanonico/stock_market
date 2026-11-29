# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Signup source", type: :system do
  before do
    driven_by(:rack_test)
    allow(Rails.configuration.x).to receive(:signup_minimum_fill_seconds).and_return(0)
  end

  context "with a visitor who arrived from a campaign link and browsed before signing up" do
    it "stores the campaign on the new account" do
      visit articles_path(utm_source: "reddit", utm_medium: "social", utm_campaign: "rsi-guide")
      visit root_path
      visit new_user_registration_path
      fill_in "user_email", with: "new@example.com"
      fill_in "user_password", with: "password123"
      fill_in "user_password_confirmation", with: "password123"
      click_button I18n.t("devise.registrations.new.sign_up_button")

      expect(User.find_by!(email: "new@example.com"))
        .to have_attributes(signup_source: "reddit", signup_medium: "social", signup_campaign: "rsi-guide")
    end
  end
end
