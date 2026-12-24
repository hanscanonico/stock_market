# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stopping an email from the email" do
  let(:user) { create(:user, :pro) }
  let(:other) { create(:user, :pro) }

  def path(kind, reader = user) = unsubscription_path(kind: kind, token: RecurringEmail.new(kind: kind, user: reader).token)

  # As Gmail's own button does: no session, no CSRF token.
  def one_click(kind) = post(path(kind), params: { "List-Unsubscribe" => "One-Click" })

  it "pauses every alert of that user only", :aggregate_failures do
    mine = create_list(:indicator_alert, 2, user: user)
    theirs = create(:indicator_alert, user: other)
    one_click("indicator_alerts")

    expect(response).to have_http_status(:ok)
    expect(mine.map { |alert| alert.reload.active }).to eq([false, false])
    expect(theirs.reload).to be_active
  end

  it "keeps the saved screens, without their emails" do
    screener = create(:saved_screener, :notifying, user: user)
    one_click("saved_screeners")

    expect(screener.reload).to have_attributes(notify: false, active: true)
  end

  it "stops following every strategy" do
    create(:arena_backtest, :example, example_symbol: "SPY")
    create(:arena_follow, user: user)
    theirs = create(:arena_follow, user: other)
    one_click("arena_follows")

    expect(Arena::Follow.all).to eq([theirs])
  end

  it "keeps the agents trading, without their emails" do
    agent = create(:arena_agent, :private_agent, user: user)
    one_click("arena_trades")

    expect(agent.reload).to have_attributes(email_trades: false, active: true)
  end

  it "stops the emails about Claude and nothing else", :aggregate_failures do
    user.update!(claude_emails_through: Date.current)
    alert = create(:indicator_alert, user: user)
    one_click("claude_trades")

    expect(user.reload.claude_emails_through).to be_nil
    expect(alert.reload).to be_active
  end

  context "with the checks on forms that production makes" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "answers a mail service, whatever browser it claims to be" do
      post path("claude_trades"), headers: { "User-Agent" => "Mozilla/5.0 (Windows NT 5.1; rv:11.0) Gecko Firefox/11.0" }

      expect(response).to have_http_status(:ok)
    end
  end

  it "only asks the reader who opens the link", :aggregate_failures do
    user.update!(claude_emails_through: Date.current)
    get path("claude_trades")

    expect(response.parsed_body.at("h1").text).to eq("Stop the emails about what Claude buys and sells?")
    expect(response.parsed_body.at("meta[name=robots]")["content"]).to include("noindex")
    expect(user.reload.claude_emails_through).to be_present
  end

  it "speaks the language of the account", :aggregate_failures do
    user.update!(locale: "fr")
    RecurringEmail::KINDS.each do |kind|
      get path(kind)
      expect(response.parsed_body.at("h1").text).to start_with("Arrêter les e-mails"), kind
      one_click(kind)
      expect(response.parsed_body.at("h1").text).to eq("C'est fait. Vous ne recevrez plus ces e-mails."), kind
    end
  end

  it "refuses a token made for another kind of email, a changed one and an unknown kind", :aggregate_failures do
    token = RecurringEmail.new(kind: "claude_trades", user: user).token
    [["indicator_alerts", token], ["claude_trades", "#{token}0"], ["passwords", token]].each do |kind, given|
      post unsubscription_path(kind: kind, token: given)
      expect(response).to have_http_status(:not_found), kind
    end
  end
end
