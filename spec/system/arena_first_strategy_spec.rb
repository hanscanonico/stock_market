# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — a member without a strategy yet" do
  let(:user) { create(:user) }

  before do
    driven_by(:rack_test)
    create(:arena_backtest, :example, example_key: "golden_cross")
    login_as(user, scope: :user)
  end

  def strategy(name) = find("li", text: name)

  it "starts an agent from a tested one", :aggregate_failures do
    visit arena_agents_path

    expect(page).to have_text("An agent follows your rules with $100,000 of fake money.")
    expect(strategy("Golden cross")).to have_text("Golden cross $112,000").and have_text("S&P 500 (SPY) $105,000")
    expect(strategy("Golden cross")).to have_text("Mar 3 to Apr 30, 2025. Worst drop: -20%, against -30% for the S&P 500 (SPY).")
    expect(strategy("Golden cross")).to have_link("See the full result", href: "/alpha-arena/examples/golden-cross")
    strategy("Golden cross").click_link("Start with these rules")

    expect(page).to have_field("Name", with: "Golden cross")
    click_button "Create agent"
    expect(page).to have_css("h1", text: "Golden cross")
    visit arena_agents_path
    expect(page).to have_text("Live agents: 1 of 1").and have_no_link("Start with these rules")
  end

  it "starts a test from one", :aggregate_failures do
    visit arena_backtests_path
    expect(strategy("Golden cross").find_link("Change its rules")[:href]).to end_with("#rules")
    strategy("Golden cross").click_link("Change its rules")

    expect(page).to have_css(".category-pill[aria-current]", text: "Golden cross")
  end

  it "says nothing of what an untested one did", :aggregate_failures do
    visit arena_agents_path

    expect(strategy("Breakout")).to have_link("Start with these rules").and have_no_css("figure").and have_no_link("See the full result")
    expect(page).to have_text("Hypothetical backtest: no real trades.")

    Arena::Backtest.delete_all
    visit arena_agents_path
    expect(page).to have_link("Start with these rules", count: 4).and have_no_text("Hypothetical backtest")
  end
end
