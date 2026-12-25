# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A long address on a small phone", :js do
  let(:email) { "a.rather.long.address.that.never.breaks@example.com" }

  before do
    accept_cookie_consent
    emulate_width(320)
  end

  after { clear_emulated_width }

  it "fits in the message that says where the link was sent, and on the page of a reset link", :aggregate_failures do
    visit new_user_registration_path
    fill_in "Email", with: email
    fill_in "Password", with: "password123"
    click_button "Sign up"
    expect(page).to have_css(".alert-success", text: "We sent a link to #{email}.")
    expect(page_overflow).to eq(0)

    visit edit_user_password_path(reset_password_token: User.sole.send_reset_password_instructions)
    expect(page).to have_css(".auth-subtitle", text: email)
    expect(page_overflow).to eq(0)
  end
end
