# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The cards that lead into an account" do
  include ActiveJob::TestHelper

  def sign_in_as(user, password: "password123")
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: password
    within("main") { click_button "Sign in" }
  end

  it "offers the other ways in on the sign-in card, each with a way back", :aggregate_failures do
    driven_by(:rack_test)
    { "Create a free account" => ["Create a free account", "Sign in"],
      "Forgot your password?" => ["Reset your password", "← Back to sign in"],
      "Didn't get the confirmation email?" => ["Confirm your email", "← Back to sign in"] }.each do |link, (title, back)|
      visit new_user_session_path
      click_link link
      expect(page).to have_css("h1", exact_text: title)

      within("main") { click_link back }
      expect(page).to have_css("h1", exact_text: "Sign in")
    end
  end

  it "tells those it keeps out how to get in", :aggregate_failures do
    driven_by(:rack_test)
    sign_in_as(create(:user), password: "not-the-password")
    expect(page).to have_text("Wrong email or password.")

    sign_in_as(create(:user, locked_at: Time.current))
    expect(page).to have_text("Your account is locked after too many failed attempts. Open the link we emailed you, or try again later.")

    sign_in_as(create(:user, :unconfirmed))
    expect(page).to have_text("Confirm your email address first: open the link we sent you.")
  end

  it "unlocks an account with the link that it emails", :aggregate_failures do
    driven_by(:rack_test)
    user = create(:user, locked_at: Time.current)
    visit new_user_unlock_path
    fill_in "Email", with: user.email
    perform_enqueued_jobs { click_button "Email me a link" }
    visit_link_of_last_email

    expect(page).to have_text("Your account has been unlocked successfully.")
    expect(user.reload).not_to be_access_locked
  end

  context "with a member whose link no longer works, on a small phone in French", :js do
    after { clear_emulated_width }

    def cut_words(button) = button.evaluate_script("this.scrollWidth - this.clientWidth")

    it "leads back to the account rather than to the sign-in card", :aggregate_failures do
      accept_cookie_consent
      login_as(create(:user, locale: :fr), scope: :user)
      emulate_width(320)
      visit edit_user_password_path(reset_password_token: "old")
      expect(page).to have_css("h1", text: "Réinitialiser votre mot de passe").and have_button("Recevoir un lien")
      expect(page_overflow).to eq(0)
      expect(cut_words(find_button("Recevoir un lien"))).to eq(0)

      click_link "← Retour à votre compte"
      expect(page).to have_css("h1", text: "Votre compte")
    end
  end
end
