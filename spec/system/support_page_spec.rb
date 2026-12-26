# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support page" do
  before { driven_by(:rack_test) }

  def questions = page.all(".section-row h2").map(&:text)

  def addresses = page.all("main a").map { |link| link[:href].delete_prefix("/fr") }

  it "leads someone who can't sign in to what solves it", :aggregate_failures do
    { "ask for a new link" => "Confirm your email", "Choose a new one" => "Reset your password",
      "Unlock it now" => "Unlock your account" }.each do |link, title|
      visit support_path
      click_link link
      expect(page).to have_css("h1", text: title)
    end
  end

  it "says how long things take as the app is set", :aggregate_failures do
    allow(Devise).to receive_messages(reset_password_within: 3.hours, maximum_attempts: 8, unlock_in: 2.hours)
    stub_const("Maintenance::RetentionJob::UNCONFIRMED_USER_RETENTION", 12.days)
    visit support_path

    expect(page).to have_text("It works for 3 hours", normalize_ws: true)
    expect(page).to have_text("After 8 wrong passwords in a row, an account is locked for 2 hours", normalize_ws: true)
    expect(page).to have_text("isn't confirmed within 12 days", normalize_ws: true)
  end

  it "leads to how alerts work" do
    visit support_path

    expect(page).to have_link("How alerts work", href: "/stock-alerts#how")
    click_link "How alerts work"
    expect(page).to have_css("section#how h2", text: "How alerts work")
  end

  it "answers the same questions in French, with the same links", :aggregate_failures do
    visit support_path
    count = questions.size
    links = addresses

    visit "/fr/support"
    expect(page).to have_css("h2", text: "J'ai oublié mon mot de passe")
    expect(questions.size).to eq(count)
    expect(addresses).to eq(links)
  end

  context "with someone signed in" do
    before { login_as(create(:user), scope: :user) }

    it "leaves out what only helps to sign in, and leads to the account", :aggregate_failures do
      visit support_path
      expect(questions.first).to eq("I want to stop an email")

      within(".section-row", text: "I want to cancel Pro") do
        expect(page).to have_text("Manage billing")
        click_link "your account page"
      end
      expect(page).to have_css("h1", text: "Your account")
    end
  end
end
