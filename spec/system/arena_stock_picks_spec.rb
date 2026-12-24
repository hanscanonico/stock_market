# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What the Claude agents hold" do
  let(:traded_on) { Date.current - 1 }

  before do
    driven_by(:rack_test)
    agent = create(:arena_agent, strategy_key: "claude_opus", name: "Claude Opus")
    round = create(:arena_round, agent: agent, started_on: traded_on)
    cloudflare = create(:stock, symbol: "NET", name: "Cloudflare")
    create(:arena_snapshot, round: round, date: traded_on)
    create(:arena_position, round: round, asset: cloudflare, entry_date: traded_on)
    create(:arena_trade, round: round, asset: cloudflare, executed_on: traded_on)
    create(:arena_decision, agent: agent, as_of: traded_on, picks: [{ asset_id: cloudflare.id, symbol: "NET", reason: "A strong trend." }])
  end

  it "opens from Claude's record and leads to an instrument", :aggregate_failures do
    visit "/alpha-arena/claude"
    within("main") { click_link "AI stock picks: what Claude holds, and why" }

    expect(page).to have_current_path("/alpha-arena/stock-picks")
    expect(page).to have_text("A strong trend.")
    within(".arena-traded") { click_link "NET" }
    expect(page).to have_current_path("/instruments/NET")
  end

  it "starts the emails about it, which stop among the alerts", :aggregate_failures do
    visit "/pricing"
    expect(page).to have_text("An email when Claude buys or sells in the Alpha Arena")

    login_as(create(:user), scope: :user)
    visit "/alpha-arena/stock-picks"
    click_button "Email me when Claude buys or sells"
    expect(page).to have_text("We email you when Claude buys or sells.")

    visit "/indicator_alerts"
    within("#claude-emails") { click_button "Stop these emails" }
    expect(page).to have_text("You won't get these emails anymore.")
    within("#claude-emails") { expect(page).to have_button("Email me when Claude buys or sells") }
  end

  it "asks a visitor to sign up for them" do
    visit "/fr/alpha-arena/stock-picks"
    click_button "Recevoir un e-mail quand Claude achète ou vend"

    expect(page).to have_text("Créez un compte gratuit pour recevoir ces e-mails.")
  end
end
