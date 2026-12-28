# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — a rotation between assets", :js do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  before do
    days = (Date.new(2024, 6, 3)..Date.new(2025, 6, 30)).select(&:on_weekday?)
    { "SPY" => 1, "VEU" => 0.5, "GLD" => -0.1, "BND" => 0 }.each do |symbol, step|
      seed_asset_values(create(:etf, symbol: symbol, name: "Fund #{symbol}"), days) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
    end
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  def list_asset(symbol)
    find_by_id("config_rotation_symbols-ts-control").send_keys(symbol)
    find("#config_rotation_symbols + .ts-wrapper .option", text: "Fund #{symbol}").click
    expect(page).to have_css("#config_rotation_symbols + .ts-wrapper .item", text: symbol)
  end

  def fall_back_on(name)
    find("#config_refuge + .ts-wrapper .ts-control").click
    find("#config_refuge + .ts-wrapper .option", text: name).click
  end

  it "is written, refused while it leaves nothing to choose, then tested", :aggregate_failures do
    visit new_arena_backtest_path
    select "Rotation", from: "Strategy"
    %w[SPY VEU].each { |symbol| list_asset(symbol) }
    fall_back_on "Nothing: hold it anyway"
    click_button "Run backtest"
    expect(page).to have_text("It would always hold everything on its list.")

    expect(page).to have_css("#config_rotation_symbols + .ts-wrapper .item", count: 2)
    fall_back_on "Fund BND"
    select "Every three months", from: "Choose again"
    fill_in "Maximum holdings", with: "1"
    fill_in "Months to look back", with: "3"
    fill_in "Start date", with: Date.new(2025, 1, 2)
    click_button "Run backtest"

    expect(page).to have_text("Running your backtest")
    perform_enqueued_jobs
    visit current_path
    expect(page).to have_css(".arena-rulebook li", text: "Holds the asset that rose the most over the last 3 months, among SPY and VEU")
    expect(page).to have_css(".arena-rulebook li", text: "Holds BND instead if it fell")
    expect(page).to have_css(".arena-rulebook li", text: "Chooses again every three months, counted from the day it starts")
  end

  it "is run again with its two numbers moved, for a Pro member", :aggregate_failures do
    user.update!(plan: "pro")
    config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[SPY VEU GLD], "top_n" => 1, "months" => 3, "refuge" => "BND" })
    test = create(:arena_backtest, :succeeded, user: user, strategy_key: "rotation", horizon: "continuous", config: config,
                                               starts_on: Date.new(2025, 1, 2), ends_on: Date.new(2025, 6, 30))
    visit arena_backtest_path(test)
    expect(page).to have_text("We can run this test up to 7 more times")
    click_button "Check my numbers"
    expect(page).to have_text("0 of 7 runs done")

    perform_enqueued_jobs
    visit current_path
    within("#numbers") do
      expect(all("thead th").map(&:text)).to eq(["Number in the rules", "-2", "-1", "+1", "+2"])
      expect(find("tr", text: "Assets held, 1")).to have_text(/— — \$1\d\d,\d{3}\s+with 2 .*with 3 /m)
      expect(find("tr", text: "Months compared, 3")).to have_text(/with 1 .*with 2 .*with 4 .*with 5 /m)
    end
  end

  it "runs live, private to its owner" do
    visit new_arena_agent_path
    fill_in "Name", with: "Winners only"
    select "Rotation", from: "Strategy"
    list_asset "GLD"
    click_button I18n.t("arena.agents.form.submit")

    expect(page).to have_css("h1", text: "Winners only").and have_text("Holds GLD if it rose over the last 6 months, and cash if it fell")
  end
end
