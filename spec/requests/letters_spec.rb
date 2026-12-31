# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Letters to oneself" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:fields) { { body: "Stay put.", fall: "10", email: "me@example.com" } }

  def write(ip: "127.0.0.1", **extra)
    post(letters_path, params: { "letter" => fields, SignupBotTrap::STAMP_PARAM => SignupBotTrap.stamp(now: 1.hour.ago), **extra },
                       env: { "REMOTE_ADDR" => ip })
  end

  describe "the form" do
    it "shows where each fall would start", :aggregate_failures do
      seed_sp500(Date.new(2026, 3, 2), 100, 75, 100, 120, 115)
      get new_letter_path

      expect(response.parsed_body.text.squish).to include("At its first close of 108.00 or less.", "At its first close of 96.00 or less.",
                                                          "The S&P 500 closed at 115.00 on")
    end

    it "says that a letter written during a fall waits for the next one" do
      dates = seed_sp500(Date.new(2026, 3, 2), 100, 89)
      get new_letter_path(locale: "fr")

      expect(response.parsed_body.text.squish).to include("Une baisse de 10 % est en cours depuis le #{I18n.l(dates[1], format: :session, locale: :fr)}")
    end

    it "keeps a letter and asks to confirm it", :aggregate_failures do
      expect { write }.to have_enqueued_job(LetterDeliveryJob)

      expect(response).to redirect_to(sent_letters_path)
      expect(Letter.sole).to have_attributes(body: "Stay put.", locale: "en")
    end

    it "answers a bot as a person, and keeps nothing", :aggregate_failures do
      write(SignupBotTrap::HONEYPOT_PARAM => "http://spam.example")

      expect(response).to redirect_to(sent_letters_path)
      expect(Letter.count).to eq(0)
    end

    it "keeps what was typed in a refused form", :aggregate_failures do
      fields[:email] = "nope"
      write

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("textarea").text.strip).to eq("Stay put.")
    end

    it "keeps the text, the address and the token out of the logs" do
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

      expect(filter.filter("letter" => fields.stringify_keys, "token" => "abc")).to eq(
        "letter" => { "body" => "[FILTERED]", "fall" => "10", "email" => "[FILTERED]" }, "token" => "[FILTERED]"
      )
    end
  end

  describe "the throttle" do
    let!(:original_store) { Rack::Attack.cache.store }

    before do
      Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
      Rack::Attack.enabled = true
      Rack::Attack.reset!
    end

    after do
      Rack::Attack.reset!
      Rack::Attack.cache.store = original_store
    end

    it "refuses a sixth letter in an hour from one connection" do
      travel_to(Time.current.beginning_of_hour) do
        6.times { |n| write("letter" => fields.merge(email: "me#{n}@example.com")) }
      end

      expect(response).to have_http_status(:too_many_requests)
    end

    it "counts the addresses of one IPv6 network together, and another network apart", :aggregate_failures do
      travel_to(Time.current.beginning_of_hour) do
        6.times { |n| write(ip: "2001:db8:1:2::#{n + 1}", **{ "letter" => fields.merge(email: "me#{n}@example.com") }) }
        expect(response).to have_http_status(:too_many_requests)
        write(ip: "2001:db8:1:3::1", **{ "letter" => fields.merge(email: "you@example.com") })
        expect(response).not_to have_http_status(:too_many_requests)
      end
    end
  end

  describe "the link of its emails" do
    let(:letter) { create(:letter, body: "Remember <b>2008</b>.", fall: 20) }
    let(:token) { letter.token }

    it "finds nothing without the letter's own token", :aggregate_failures do
      get my_letter_path
      expect(response).to have_http_status(:not_found)

      get my_letter_path(token: letter.id)
      expect(response).to have_http_status(:not_found)
    end

    it "says an old link has expired and what brings a new one, as it says to a made-up one", :aggregate_failures do
      old = token
      travel Letter::LINK_LIFE + 1.day
      pages = [old, "made-up"].map do |link|
        get my_letter_path(token: link)
        [response.status, response.parsed_body.at("main").text.squish]
      end

      expect(pages.uniq.size).to eq(1)
      expect(pages.first[0]).to eq(404)
      expect(pages.first[1]).to include("This link has expired", "works for 13 months", "a reminder comes once a year with a new link")
      expect(pages.first[1]).not_to include(letter.email)
    end

    it "says so in the reader's language, to a post too", :aggregate_failures do
      patch my_letter_path, params: { token: "made-up", letter: { body: "x", fall: "10" } }, headers: { "Accept-Language" => "fr" }

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body.at("h1").text).to eq("Ce lien a expiré")
    end

    it "asks to confirm, without showing the letter, and with no analytics", :aggregate_failures do
      get my_letter_path(token: token)

      expect(response.body).to include("Confirm your letter").and(include("has fallen 20%"))
      expect(response.body).not_to include("2008", "posthog", "googletagmanager")
    end

    it "confirms it", :aggregate_failures do
      post confirm_my_letter_path, params: { token: token }

      expect(response).to redirect_to(my_letter_path(token: token))
      expect(letter.reload).to be_confirmed
    end

    it "deletes it for an address that didn't write it", :aggregate_failures do
      delete my_letter_path, params: { token: token }

      expect(response).to redirect_to(new_letter_path)
      expect(Letter.exists?(letter.id)).to be(false)
    end

    it "speaks the letter's language" do
      letter.update!(locale: "fr")
      get my_letter_path(token: token)

      expect(response.body).to include("Confirmez votre lettre")
    end

    context "with a confirmed letter" do
      before { letter.update!(confirmed_at: 1.day.ago, after_date: Date.yesterday) }

      it "shows it as text" do
        get my_letter_path(token: token)

        expect(response.body).to include("Remember &lt;b&gt;2008&lt;/b&gt;.")
      end

      it "saves a change", :aggregate_failures do
        patch my_letter_path, params: { token: token, letter: { body: "Breathe.", fall: "10" } }

        expect(response).to redirect_to(my_letter_path(token: token))
        expect(letter.reload).to have_attributes(body: "Breathe.", fall: 10)
      end

      it "refuses an empty letter" do
        patch my_letter_path, params: { token: token, letter: { body: "", fall: "10" } }

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "can't change a letter that isn't confirmed" do
      patch my_letter_path, params: { token: token, letter: { body: "Breathe.", fall: "10" } }

      expect(letter.reload.body).to eq("Remember <b>2008</b>.")
    end
  end
end
