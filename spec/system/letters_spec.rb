# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A letter to oneself, for the next fall", :forgery_protection do
  include ActiveJob::TestHelper

  before { seed_sp500(Date.new(2026, 3, 2), 100, 75, 100, 120, 115) }

  def write_letter(text, address, fall:, submit:, answer:)
    find("textarea").set(text)
    choose "letter_fall_#{fall}"
    find_field(type: "email").set(address)
    perform_enqueued_jobs do
      click_button submit
      expect(page).to have_css("h1", text: answer)
    end
  end

  # In a real browser, whose Origin header the forms' CSRF check reads.
  it "is written, confirmed, changed and deleted without an account", :aggregate_failures, :js do
    visit new_letter_path
    expect(page).to have_text("Why do I own what I own?")
    write_letter("Don't sell. Remember 2020.", "me@example.com", fall: 20, submit: "Keep my letter until then",
                                                                 answer: "Check your inbox")

    visit_link_of_last_email(to: "my-letter")
    expect(page).to have_text("Was it you?").and have_no_text("Remember 2020")
    click_button "Yes, keep my letter"
    expect(page).to have_text("Your letter is kept.")
    expect(page).to have_field(with: "Don't sell. Remember 2020.")

    find("textarea").set("Breathe first.")
    choose "10% from its high"
    click_button "Save the changes"
    expect(page).to have_text("Your changes are saved.")
    expect(Letter.sole).to have_attributes(body: "Breathe first.", fall: 10)

    click_button "Delete my letter"
    expect(page).to have_text("Your letter is deleted.")
    expect(Letter.count).to eq(0)
  end

  it "is written and confirmed in French", :aggregate_failures do
    visit new_letter_path(locale: "fr")
    write_letter("Ne vends pas.", "moi@example.com", fall: 10, submit: "Garder ma lettre jusque-là",
                                                     answer: "Regardez votre boîte de réception")
    expect(ActionMailer::Base.deliveries.last.subject).to eq("Confirmez votre lettre à vous-même")

    visit_link_of_last_email(to: "my-letter")
    click_button "Oui, gardez ma lettre"
    expect(page).to have_text("Votre lettre est gardée.")
  end
end
