# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A password being typed", :js do
  before do
    accept_cookie_consent
    visit new_user_registration_path
    fill_in "Email", with: "new@example.com"
    fill_in "Password", with: "Walnut-42"
  end

  after { clear_emulated_width }

  def size_of(id) = page.evaluate_script("(({ offsetWidth, offsetHeight }) => [offsetWidth, offsetHeight])(document.getElementById('#{id}'))")

  it "is shown and hidden again by the button beside it, which says so", :aggregate_failures do
    size = size_of("user_password")
    expect(size.last).to eq(size_of("user_email").last)

    click_button "Show"
    expect(page).to have_field("Password", with: "Walnut-42", type: "text")
    expect(page).to have_css(".password-field button", exact_text: "Hide password", normalize_ws: true).and have_css("[role=status]", text: "Your password is visible")
    expect(size_of("user_password")).to eq(size)

    click_button "Hide"
    expect(page).to have_field("Password", type: "password")
    expect(page).to have_css(".password-field button", exact_text: "Show password", normalize_ws: true).and have_css("[role=status]", text: "Your password is hidden")
  end

  it "is asked for once, and hidden as it is sent", :aggregate_failures do
    page.execute_script("addEventListener('turbo:submit-start', () => { window.sentAs = document.querySelector('#user_password').type })")
    click_button "Show"
    click_button "Sign up"

    expect(page).to have_current_path(root_path)
    expect(page.evaluate_script("window.sentAs")).to eq("password")
    expect(User.find_by!(email: "new@example.com").valid_password?("Walnut-42")).to be(true)
  end

  it "is gone from the page found again with Back" do
    click_button "Show"
    within(".auth-links") { click_link "Sign in" }
    expect(page).to have_current_path(new_user_session_path)
    page.go_back

    expect(page).to have_field("Password", with: "", type: "password")
  end

  it "is hidden on a page left for another site, which the browser keeps as it was" do
    click_button "Show"
    page.execute_script("dispatchEvent(new PageTransitionEvent('pagehide', { persisted: true }))")

    expect(page).to have_field("Password", with: "Walnut-42", type: "password")
  end

  it "keeps the whole width of a small phone if the text is twice as large" do
    emulate_width(320)
    page.execute_script("document.documentElement.style.fontSize = '200%'")

    expect(size_of("user_password").first).to eq(page.evaluate_script("document.querySelector('.password-field').offsetWidth"))
  end

  it "stays there to be completed, if it is too short" do
    fill_in "Password", with: "abc"
    click_button "Sign up"

    expect(page).to have_css("#user_password:focus:invalid").and have_field("Password", with: "abc")
  end
end
