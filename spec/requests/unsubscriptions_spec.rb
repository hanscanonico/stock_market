# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stopping an email from the email" do
  let(:user) { create(:user, :pro) }
  let(:other) { create(:user, :pro) }

  def path(kind, reader = user) = unsubscription_path(kind: kind, token: RecurringEmail.new(kind: kind, user: reader).token)

  # As Gmail's own button does: no session, no CSRF token.
  def one_click(kind) = post(path(kind), params: { "List-Unsubscribe" => "One-Click" })

  it "asks first, under the bar of the site" do
    get path("indicator_alerts")

    expect(response.parsed_body.at_css("header.navbar-bar a.navbar-logo")[:href]).to eq(root_path)
  end

  it "pauses every alert of that user only", :aggregate_failures do
    mine = create_list(:indicator_alert, 2, user: user)
    theirs = create(:indicator_alert, user: other)
    one_click("indicator_alerts")

    expect(response).to have_http_status(:ok)
    expect(mine.map { |alert| alert.reload.active }).to eq([false, false])
    expect(theirs.reload).to be_active
  end

  it "keeps the saved searches, without their emails", :aggregate_failures do
    mine, theirs = [user, other].map { |owner| create(:saved_screener, :notifying, user: owner) }
    one_click("saved_screeners")

    expect(mine.reload).to have_attributes(notify: false, active: true)
    expect(theirs.reload).to be_notify
  end

  it "stops following every strategy" do
    create(:arena_backtest, :example, example_symbol: "SPY")
    create(:arena_follow, user: user)
    theirs = create(:arena_follow, user: other)
    one_click("arena_follows")

    expect(Arena::Follow.all).to eq([theirs])
  end

  it "keeps the agents trading, without their emails", :aggregate_failures do
    mine, theirs = [user, other].map { |owner| create(:arena_agent, :private_agent, user: owner) }
    one_click("arena_trades")

    expect(mine.reload).to have_attributes(email_trades: false, active: true)
    expect(theirs.reload).to be_email_trades
  end

  it "stops the emails about Claude and nothing else", :aggregate_failures do
    user.update!(claude_emails_through: Date.current)
    alert = create(:indicator_alert, user: user)
    one_click("claude_trades")

    expect(user.reload.claude_emails_through).to be_nil
    expect(alert.reload).to be_active
  end

  it "stops the alerts that the end of Pro had paused for good: a return to Pro leaves them off" do
    alert = create(:price_alert, user: user, active: false, paused_by_plan: true)
    one_click("indicator_alerts")
    user.update!(plan: :pro)
    Users::KeepToPlanService.call(user)

    expect(alert.reload).not_to be_active
  end

  it "stops the emails about a watchlist, and keeps the watchlist", :aggregate_failures do
    [user, other].each { |owner| owner.update!(watchlist_move_percent: 5) }
    item = create(:watchlist_item, user: user)
    one_click("watchlist_moves")

    expect([user, other].map { |owner| owner.reload.watchlist_move_percent }).to eq([nil, 5])
    expect(user.watchlist_items).to eq([item])
  end

  it "stops the rest of the welcome emails, and nothing else", :aggregate_failures do
    alert = create(:indicator_alert, user: user)
    one_click("welcome")

    expect(user.reload.welcome_emails_from).to be_nil
    expect(alert.reload).to be_active
  end

  context "with the checks on forms that production makes", :forgery_protection do
    it "answers mail services and readers, whatever their browser", :aggregate_failures do
      %i[get post].each do |verb|
        public_send(verb, path("claude_trades"), headers: { "User-Agent" => "Mozilla/5.0 (Windows NT 5.1; rv:11.0) Gecko Firefox/11.0" })

        expect(response).to have_http_status(:ok), verb
      end
    end
  end

  it "only asks the reader who opens the link", :aggregate_failures do
    user.update!(claude_emails_through: Date.current)
    get path("claude_trades")

    expect(response.parsed_body.at("h1").text).to eq("Stop the emails about what Claude buys and sells?")
    expect(response.parsed_body.at("meta[name=robots]")["content"]).to include("noindex")
    expect(user.reload.claude_emails_through).to be_present
  end

  it "gives its address to no analytics tool and no next page", :aggregate_failures do
    get path("claude_trades")

    expect(response.parsed_body.css("script, meta[name^=posthog], meta[name^=sentry]")).to be_empty
    expect(response.parsed_body.at("meta[name=referrer]")["content"]).to eq("strict-origin")
  end

  it "leads back to what the emails were about" do
    links = RecurringEmail::KINDS.map do |kind|
      one_click(kind)
      response.parsed_body.at("main a")["href"]
    end

    expect(links).to eq([indicator_alerts_path, saved_screeners_path, arena_examples_path, arena_agents_path,
                         arena_stock_picks_path, watchlist_path, root_path])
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
