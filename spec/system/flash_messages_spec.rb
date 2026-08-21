# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Flash messages", type: :system do
  before { driven_by(:rack_test) }

  let(:user) { create(:user) }

  it "announces a notice politely" do
    visit new_user_session_path
    fill_in "user_email", with: user.email
    fill_in "user_password", with: user.password
    click_button I18n.t("devise.sessions.new.sign_in_button")

    expect(page).to have_css('.alert-success[role="status"][aria-live="polite"]',
                             text: I18n.t("devise.sessions.signed_in"))
  end

  it "announces an error assertively" do
    visit new_user_session_path
    fill_in "user_email", with: user.email
    fill_in "user_password", with: "wrong-password"
    click_button I18n.t("devise.sessions.new.sign_in_button")

    expect(page).to have_css('.alert-error[role="alert"]',
                             text: I18n.t("devise.failure.invalid", authentication_keys: "email"))
  end
end
