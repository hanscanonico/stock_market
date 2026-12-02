# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — backtests", type: :system do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  before do
    Flipper.enable_actor(:arena_backtests, user)
    dates = (Date.new(2025, 2, 3)..Date.new(2025, 3, 28)).reject { |date| date.saturday? || date.sunday? }
    3.times do |n|
      seed_asset_values(create(:stock, symbol: "S#{n}"), dates) do |_date, i|
        close = 100 + (i * (n + 1)) + (i.odd? ? n : -n)
        { open: close, close: close }
      end
    end
    seed_asset_values(create(:etf, symbol: "SPY"), dates) { |_date, i| { open: 400 + i, close: 400 + i } }
  end

  def run_backtest
    visit new_arena_backtest_path(strategy_key: "momentum_5d")
    fill_in "config_momentum_5d_top_n", with: "2"
    select I18n.t("arena.horizons.week"), from: I18n.t("arena.backtests.form.horizon")
    fill_in I18n.t("arena.backtests.form.starts_on"), with: "2025-03-03"
    fill_in I18n.t("arena.backtests.form.ends_on"), with: "2025-03-28"
    click_button I18n.t("arena.backtests.form.submit")
  end

  it "runs a strategy over a past window and shows what $100k became, round by round" do
    driven_by(:rack_test)
    login_as(user, scope: :user)

    run_backtest
    expect(page).to have_content(I18n.t("arena.backtests.show.running"))

    perform_enqueued_jobs
    visit current_path

    expect(page).to have_content("$100,000 became")
    expect(page).to have_content(I18n.t("arena.backtests.hypothetical"))
    expect(page).to have_content("Prices through March 28, 2025")
    expect(page).to have_content("bought into SPY on the first day and held, with no fees")
    expect(page).to have_css("table.assets-table tbody tr", count: 4)

    click_link "1"
    expect(page).to have_content("Round 1")
    expect(page).to have_content(I18n.t("arena.agent.buy"))
  end

  it "links to backtests from the Arena" do
    driven_by(:rack_test)
    login_as(user, scope: :user)

    visit alpha_arena_path
    click_link I18n.t("arena.cta.backtest")

    expect(page).to have_current_path(new_arena_backtest_path)
  end

  context "when the same backtest is asked for again" do
    it "opens the earlier run" do
      driven_by(:rack_test)
      login_as(user, scope: :user)
      run_backtest
      first_run = current_path
      perform_enqueued_jobs

      run_backtest

      expect(page).to have_current_path(first_run)
      expect(page).to have_content(I18n.t("arena.backtests.flash.reopened"))
    end
  end

  it "prefills the form from an agent and hands a finished run to the agent form" do
    driven_by(:rack_test)
    agent = create(:arena_agent, strategy_key: "dog_of_week", horizon: "month", config: { "top_n" => 3, "lookback" => 7 })
    login_as(user, scope: :user)

    visit alpha_arena_agent_path(agent.slug)
    click_link I18n.t("arena.agent.backtest")

    expect(page).to have_select(I18n.t("arena.agents.form.strategy"), selected: "Dog Catcher")
    expect(page).to have_select(I18n.t("arena.backtests.form.horizon"), selected: I18n.t("arena.horizons.month"))
    expect(page).to have_field("config_dog_of_week_lookback", with: "7")
  end

  context "with JavaScript" do
    it "shows only the chosen strategy's settings" do
      driven_by(:selenium_chrome_headless)
      login_as(user, scope: :user)

      visit new_arena_backtest_path
      select "Mean Reverter", from: I18n.t("arena.agents.form.strategy")

      expect(page).to have_field("config_oversold_rsi_max_rsi")
      expect(page).to have_no_field("config_momentum_5d_lookback")
    end
  end
end
