# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An email at the next cross, without an account" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:closes) { ([100] * 210) + ([110] * 60) }
  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:stamp) { SignupBotTrap.stamp(now: 1.minute.ago) }

  before do
    sessions = (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def ask(email = "reader@example.com", symbol: "^GSPC", path: "/cross-emails", **params)
    post path, params: { email: email, symbol: symbol, form_stamp: stamp, **params }
  end

  def waiting(golden: false, confirmed_at: nil, email: "reader@example.com", locale: "en")
    CrossEmail.create!(email: email, asset: index, golden: golden, after_date: Date.new(2024, 1, 1), locale: locale,
                       confirmed_at: confirmed_at)
  end

  describe "asking" do
    it "answers alike for a new address and one that waits already, and emails only the new one", :aggregate_failures do
      ask
      first = response.location
      ask(" Reader@Example.com ")

      expect(response.location).to eq(first)
      expect(first).to end_with("/cross-emails/sent")
      expect(enqueued_jobs.count { |job| job["job_class"] == "CrossEmailDeliveryJob" }).to eq(1)
      expect(CrossEmail.sole).to have_attributes(email: "reader@example.com", golden: false, confirmed_at: nil)
    end

    it "keeps the language of the page" do
      ask(path: "/fr/cross-emails")

      expect([CrossEmail.sole.locale, response.location]).to eq(["fr", "http://www.example.com/fr/cross-emails/sent"])
    end

    it "gives a bot the same answer and stores nothing", :aggregate_failures do
      ask(website: "https://spam.example")

      expect(response.location).to end_with("/cross-emails/sent")
      expect(CrossEmail.count).to eq(0)
      expect(enqueued_jobs).to be_empty
    end

    it "asks again for an address that can't be one", :aggregate_failures do
      ask("not an address")

      expect(flash[:alert]).to eq("Please enter a valid email address.")
      expect(CrossEmail.count).to eq(0)
    end

    it "asks to come back tomorrow once the day's emails are spent", :aggregate_failures do
      CrossEmailTally.create!(day: Date.current, event: "requested", count: CrossEmailTally::CONFIRMATIONS_PER_DAY)
      ask

      expect(flash[:alert]).to eq("We have sent all the emails we can today. Please try again tomorrow.")
      expect(CrossEmail.count).to eq(0)
    end

    it "says the same to an address that waits already once the day's emails are spent" do
      waiting(email: "known@example.com")
      CrossEmailTally.create!(day: Date.current, event: "requested", count: CrossEmailTally::CONFIRMATIONS_PER_DAY)
      answers = %w[known@example.com new@example.com].map do |email|
        ask(email)
        [response.location, flash[:alert]]
      end

      expect(answers.uniq.size).to eq(1)
    end

    it "keeps the address out of the logs" do
      expect(Rails.application.config.filter_parameters.any? { |filter| filter.to_s.include?("email") }).to be(true)
    end
  end

  describe "confirming" do
    let(:cross_email) { waiting }
    let(:path) { cross_email_confirmation_path(token: cross_email.confirmation_token) }

    it "only asks as the link opens, since mail filters open links too", :aggregate_failures do
      get path

      expect(response.parsed_body.at_css("form[action='#{path}'] button").text).to eq("Yes, email me")
      expect(cross_email.reload.confirmed_at).to be_nil
    end

    it "confirms with the click, and offers to delete the address", :aggregate_failures do
      post path

      expect(cross_email.reload.confirmed_at).to be_present
      expect(response.parsed_body.at_css("a[href='#{cross_email_stop_path(token: cross_email.stop_token)}']")).to be_present
    end

    context "with the checks on forms that production makes", :forgery_protection do
      it "confirms with the form of the page, which keeps its origin", :aggregate_failures do
        get path
        token = response.parsed_body.at_css("form[action='#{path}'] input[name=authenticity_token]")["value"]
        post path, params: { authenticity_token: token }, headers: { "Origin" => "http://www.example.com" }

        expect(response).to have_http_status(:ok)
        expect(cross_email.reload.confirmed_at).to be_present
      end

      it "confirms nothing posted from elsewhere" do
        post path, headers: { "Origin" => "null" }

        expect(cross_email.reload.confirmed_at).to be_nil
      end
    end

    context "when the link opens again" do
      it "says the address waits once confirmed,", :aggregate_failures do
        post path
        get path

        expect(response.parsed_body.at_css("h1").text).not_to eq("This link has expired")
        expect(response.parsed_body.at_css("form[action='#{path}']")).to be_nil
        expect(response.parsed_body.at_css("a[href='#{cross_email_stop_path(token: cross_email.stop_token)}']")).to be_present
      end
    end

    it "answers in the language of the page where the address was left" do
      get cross_email_confirmation_path(token: waiting(locale: "fr").confirmation_token)

      expect(response.parsed_body.at_css("h1").text).to eq("Confirmez votre adresse")
    end

    it "says that the link has expired after two days", :aggregate_failures do
      token = cross_email.confirmation_token
      travel CrossEmail::UNCONFIRMED_LIFE + 1.minute
      post cross_email_confirmation_path(token: token)

      expect(response.parsed_body.at_css("h1").text).to eq("This link has expired")
      expect(cross_email.reload.confirmed_at).to be_nil
    end

    it "loads no analytics tool on the page of the link" do
      get path

      expect(response.body).not_to match(/posthog|googletagmanager/i)
    end
  end

  describe "stopping" do
    let(:cross_email) { waiting(confirmed_at: 1.day.ago) }
    let(:path) { cross_email_stop_path(token: cross_email.stop_token) }

    it "only asks as the link opens", :aggregate_failures do
      get path

      expect(response.parsed_body.at_css("h1").text).to eq("Cancel the email at the next death cross on the S&P 500?")
      expect(CrossEmail.count).to eq(1)
    end

    it "deletes the address with the one-click post of a mail app, without a session", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true
      post path, params: { "List-Unsubscribe" => "One-Click" }

      expect(response).to have_http_status(:ok)
      expect(CrossEmail.count).to eq(0)
      expect(CrossEmailTally.find_by(event: "stopped").count).to eq(1)
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "says the same of an address that is already gone", :aggregate_failures do
      token = cross_email.stop_token
      cross_email.destroy!
      post cross_email_stop_path(token: token)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("h1").text).to eq("Done")
    end
  end

  describe "asking again from the email at a cross" do
    let(:token) { CrossEmailRenewal.new(email: "reader@example.com", symbol: "^GSPC", locale: "en").token }

    it "only asks as the link opens" do
      get cross_email_renewal_path(token: token)

      expect([CrossEmail.count, response.parsed_body.at_css("h1").text]).to eq([0, "One email at the next cross"])
    end

    it "waits for the next cross with the click, with no confirmation to send", :aggregate_failures do
      post cross_email_renewal_path(token: token)

      expect(CrossEmail.sole).to have_attributes(email: "reader@example.com", golden: false, confirmed_at: be_present)
      expect(enqueued_jobs).to be_empty
      expect(response.parsed_body.at_css("h1").text).to eq("Confirmed")
    end

    it "accepts the click from the form of the page, which keeps its origin", :forgery_protection do
      path = cross_email_renewal_path(token: token)
      get path
      post path, params: { authenticity_token: response.parsed_body.at_css("form[action='#{path}'] input[name=authenticity_token]")["value"] },
                 headers: { "Origin" => "http://www.example.com" }

      expect(CrossEmail.count).to eq(1)
    end

    it "refuses a token that was tampered with" do
      post cross_email_renewal_path(token: "#{token}x")

      expect([CrossEmail.count, response.parsed_body.at_css("h1").text]).to eq([0, "This link has expired"])
    end
  end
end
