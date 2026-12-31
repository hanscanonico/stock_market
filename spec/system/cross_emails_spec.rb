# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An email at the next cross, without an account" do
  include ActiveJob::TestHelper

  # Flat, then a step up: a golden cross, so the death cross comes next.
  let(:closes) { ([100] * 210) + ([110] * 60) }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(closes.size + 60) }

  before do
    driven_by(:rack_test)
    { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40 Index" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), sessions.first(closes.size)) do |_date, i|
        { open: closes[i], close: closes[i] }
      end
    end
  end

  def last_email = ActionMailer::Base.deliveries.last

  def link_in(email, text)
    href = Nokogiri::HTML(email.html_part.body.decoded).css("a").find { |link| link.text.squish == text }["href"]
    URI(href).request_uri
  end

  def death_cross_on(symbol)
    asset = Asset.find_by!(symbol: symbol)
    seed_asset_values(asset, sessions.last(60)) { { open: 50, close: 50 } }
    asset.update!(last_synced_at: Time.current)
  end

  def leave_address(email)
    within("#cross-email-gspc") do
      fill_in "cross-email-gspc-email", with: email
      click_button "Email me"
    end
  end

  it "asks, confirms, sends the one email at the cross, then forgets the address", :aggregate_failures do
    visit "/golden-death-crosses"
    expect(page).to have_text("Email me once, the morning after the next death cross on the S&P 500.")
    expect(page).to have_no_link("Get an alert at the next death cross")

    leave_address("reader@example.com")
    expect(page).to have_css("h1", text: "Check your inbox")
    perform_enqueued_jobs

    expect(last_email.subject).to eq("Confirm: one email at the next death cross (S&P 500)")
    visit link_in(last_email, "Confirm my address")
    click_button "Yes, email me"
    expect(page).to have_css("h1", text: "Confirmed")

    death_cross_on("^GSPC")
    expect { CrossEmailsJob.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
    expect(last_email.subject).to eq("S&P 500: death cross")
    expect(last_email.html_part.body.decoded).to include("we have deleted your address")
    expect(CrossEmail.count).to eq(0)

    expect { CrossEmailsJob.perform_now }.not_to change(ActionMailer::Base.deliveries, :size)
  end

  it "waits for the next one too with a new click in the email, and counts the account that the email brings", :aggregate_failures do
    CrossEmail.create!(email: "reader@example.com", asset: Asset.find_by!(symbol: "^GSPC"), golden: false,
                       after_date: sessions[closes.size - 1], locale: "en", confirmed_at: 1.day.ago)
    death_cross_on("^GSPC")
    CrossEmailsJob.perform_now
    email = last_email

    visit link_in(email, "Tell me about the next one too")
    click_button "Yes, email me"
    expect(CrossEmail.sole).to have_attributes(golden: true, confirmed_at: be_present)

    visit link_in(email, "create an account")
    fill_in "user_email", with: "reader@example.com"
    fill_in "user_password", with: "password123"
    click_button I18n.t("devise.registrations.new.sign_up_button")
    expect(User.find_by!(email: "reader@example.com").signup_source).to eq("cross_email")
  end

  it "deletes the address on request, before any cross" do
    visit "/golden-death-crosses"
    leave_address("reader@example.com")
    perform_enqueued_jobs
    visit link_in(last_email, "Delete my address now")
    click_button "Delete my address"

    expect([page.find("h1").text, CrossEmail.count]).to eq(["Done", 0])
  end

  it "speaks French in the guide, with the index of the reader's choice", :aggregate_failures do
    visit "/fr/articles/golden-cross-et-death-cross"
    within("#cross-email-any") do
      select "CAC 40", from: "cross-email-any-symbol"
      fill_in "cross-email-any-email", with: "lecteur@example.com"
      click_button "Me prévenir"
    end
    expect(page).to have_css("h1", text: "Consultez votre boîte de réception")
    perform_enqueued_jobs

    expect(last_email.subject.gsub(/[[:space:]]/, " ")).to eq("Confirmez : un e-mail au prochain death cross (CAC 40)")
    visit link_in(last_email, "Confirmer mon adresse")
    click_button "Oui, prévenez-moi"
    expect(page).to have_css("h1", text: "C'est confirmé")
    expect(CrossEmail.sole).to have_attributes(locale: "fr", asset: Asset.find_by!(symbol: "^FCHI"))
  end

  it "keeps the alert for a member" do
    login_as(create(:user), scope: :user)
    visit "/golden-death-crosses"

    expect(page).to have_text("The last cross was a golden cross").and have_no_css("#cross-email-gspc")
  end
end
