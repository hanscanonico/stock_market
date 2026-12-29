# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — a mix of one's own", :js do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  before do
    days = (Date.new(2024, 11, 1)..Date.new(2025, 3, 28)).select(&:on_weekday?)
    { "VTI" => 1, "BND" => 0, "GLD" => 0.5, "SPY" => 1 }.each do |symbol, step|
      seed_asset_values(create(:etf, symbol: symbol, name: "Fund #{symbol}"), days) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
    end
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  def total = find("[data-mix-total-target=total]")

  def choose_asset(row, name)
    find("#config_mix_#{row}_symbol + .ts-wrapper .ts-control").click
    find("#config_mix_#{row}_symbol + .ts-wrapper .option", text: name).click
  end

  it "starts from 60% stocks and 40% bonds, adds the percentages up as they change, and shows what the mix became", :aggregate_failures do
    visit new_arena_backtest_path
    find("summary", text: "More examples").click
    click_link "60/40 portfolio"
    expect(total).to have_text("Total: 100%.", exact: true)

    fill_in "Percentage of asset 1", with: "70"
    expect(total).to have_text("Total: 110%. It can't go over 100%.").and match_css(".text-error")
    fill_in "Percentage of asset 1", with: "50"
    expect(total).to have_text("Total: 90%. The other 10% stays in cash.")
    fill_in "Percentage of asset 2", with: "30"
    choose_asset 2, "Fund GLD"
    fill_in "Percentage of asset 3", with: "12.5"
    expect(total).to have_text("Total: 92.5%. The other 7.5% stays in cash.")
    select "Every month", from: "Rebalance"
    fill_in "Start date", with: Date.new(2025, 1, 2)
    click_button "Run the test"

    expect(page).to have_text("Running your backtest")
    perform_enqueued_jobs
    visit current_path
    expect(page).to have_css(".arena-rulebook li", text: "Holds 50% VTI, 30% BND, and 12.5% GLD")
    expect(page).to have_css(".arena-rulebook li", text: "Keeps the other 7.5% in cash")
    expect(page).to have_css(".arena-rulebook li", text: "Rebalances on the first trading day of each month")
    expect(page).to have_text(/Never rebalanced, the same mix would have become \$[\d,]+: \$[\d,]+ (more|less)/)
  end

  it "keeps a refused mix as it was written, on the way back too", :aggregate_failures do
    visit new_arena_backtest_path(strategy_key: "fixed_mix")
    fill_in "Percentage of asset 2", with: "50"
    click_button "Run the test"

    expect(page).to have_text("The percentages add up to 110%. They can't go over 100%.")
    expect(page).to have_field("Percentage of asset 2", with: "50")
    expect(total).to have_text("Total: 110%")

    fill_in "Percentage of asset 1", with: "45"
    click_link "← My backtests"
    expect(page).to have_css("h1", text: "My backtests")
    page.go_back
    expect(page).to have_field("Percentage of asset 1", with: "45")
    expect(total).to have_text("Total: 95%")
  end

  it "runs a mix live, private to its owner" do
    visit new_arena_agent_path
    fill_in "Name", with: "Lazy sixty forty"
    select "Fixed mix", from: "Strategy"
    click_button I18n.t("arena.agents.form.submit")

    expect(page).to have_css("h1", text: "Lazy sixty forty").and have_text("Holds 60% VTI and 40% BND")
  end
end
