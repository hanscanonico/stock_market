# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Emails about Claude's trades" do
  let(:user) { create(:user) }
  let(:round) { create(:arena_round, agent: create(:arena_agent, strategy_key: "claude_opus")) }
  let(:page) { "/alpha-arena/stock-picks" }
  let(:traded_on) { Date.current - 2 }

  before do
    asset = create(:stock)
    create(:arena_snapshot, round: round, date: traded_on)
    create(:arena_position, round: round, asset: asset, entry_date: traded_on)
    create(:arena_trade, round: round, asset: asset, executed_on: traded_on)
  end

  def button = response.parsed_body.at("form[action$='/stock-picks/emails'], form[action$='/stock-picks/emails/new']")

  it "sends a visitor to sign up, then back to the page", :aggregate_failures do
    get page
    expect(button["action"]).to eq("/alpha-arena/stock-picks/emails/new")

    get new_arena_claude_emails_path
    expect(response).to redirect_to(new_user_registration_path)
    expect(flash[:notice]).to start_with("Create a free account to get these emails.")

    post user_session_path, params: { user: { email: user.email, password: user.password } }
    expect(response).to redirect_to(page)
  end

  it "refuses to start emails for a visitor" do
    post arena_claude_emails_path

    expect(response).to redirect_to(new_user_session_path)
  end

  context "with a signed-in user" do
    before { sign_in user }

    it "starts the emails with the next trades", :aggregate_failures do
      post arena_claude_emails_path
      expect(response).to redirect_to(page)
      expect(flash[:notice]).to start_with("Done.")
      expect(user.reload).to have_attributes(claude_emails_through: traded_on, activated_at: be_present)

      get page
      expect(response.body).to include("We email you when Claude buys or sells.", "Stop these emails")
    end

    it "starts them from today while Claude has yet to trade" do
      Arena::Trade.delete_all
      post arena_claude_emails_path

      expect(user.reload.claude_emails_through).to eq(Date.current)
    end

    it "keeps an unsent email if asked twice" do
      user.update!(claude_emails_through: traded_on - 1)

      expect { post arena_claude_emails_path }.not_to(change { user.reload.claude_emails_through })
    end

    it "stops them from the page of alerts", :aggregate_failures do
      user.update!(claude_emails_through: traded_on)
      get indicator_alerts_path
      expect(response.parsed_body.at("#claude-emails").text).to include("Stop these emails")

      delete arena_claude_emails_path(locale: :fr), headers: { "Referer" => "http://www.example.com/indicator_alerts" }
      expect(response).to redirect_to("http://www.example.com/indicator_alerts")
      expect(flash[:notice]).to eq("Vous ne recevrez plus ces e-mails.")
      expect(user.reload.claude_emails_through).to be_nil
    end
  end
end
