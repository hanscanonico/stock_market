# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A stranger trying Pro from the pricing page" do
  include ActiveJob::TestHelper

  let(:trial_on) { "Your free Pro trial is on until" }

  before do
    driven_by(:rack_test)
    visit new_subscription_path
    within(".pricing-plan-pro") { click_button "Try Pro free for 7 days" }
  end

  def fill_in_account
    within("main") do
      fill_in "Email", with: "stranger@example.com"
      fill_in "Password", with: "password123"
    end
  end

  it "gets it with a new account, in whatever browser the emailed link opens", :aggregate_failures do
    expect(page).to have_text("your 7 days of Pro start as soon as you sign in").and have_text("Pro free to try for 7 days")
    fill_in_account
    perform_enqueued_jobs { click_button "Sign up" }

    Capybara.using_session(:phone) do
      visit_link_of_last_email
      expect(page).to have_text("successfully confirmed").and have_no_text(trial_on)
      fill_in_account
      within("main") { click_button "Sign in" }
      expect(page).to have_text(trial_on)
      visit root_path
      expect(page).to have_no_text(trial_on)
    end
  end

  it "gets it at once with a Google account", :aggregate_failures do
    mock_google_auth
    click_button "Continue with Google"

    expect(page).to have_current_path(new_subscription_path).and have_text(trial_on)
    expect(User.last).to be_pro_trial_running
  end
end
