# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — backtests" do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  before do
    dates = (Date.new(2024, 10, 1)..Date.new(2025, 3, 28)).reject { |date| date.saturday? || date.sunday? }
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
    find("summary", text: "Trading costs and rounds").click
    select I18n.t("arena.horizons.week"), from: I18n.t("arena.backtests.form.horizon")
    pick_window
    click_button I18n.t("arena.backtests.form.submit")
  end

  def pick_window(starts_on = Date.new(2025, 3, 3))
    fill_in I18n.t("arena.backtests.form.starts_on"), with: starts_on
    fill_in I18n.t("arena.backtests.form.ends_on"), with: Date.new(2025, 3, 28)
  end

  def open_browser
    driven_by(:selenium_chrome_headless)
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  it "runs a strategy over a past window and shows what $100k became, round by round" do
    open_browser

    run_backtest
    expect(page).to have_text(I18n.t("arena.backtests.show.running"))

    perform_enqueued_jobs
    visit current_path

    expect(page).to have_text("$100,000 became")
    expect(page).to have_text(I18n.t("arena.backtests.hypothetical"))
    expect(page).to have_text("Mar 3 to Mar 28, 2025", count: 1)
    expect(page).to have_text(/\$100,000 became \$[\d,]+: \$[\d,]+ (more|less) than (simply )?holding the S&P 500/)
    expect(page).to have_css("#rounds tbody tr", count: 4)

    within("#rounds") { click_link "1" }
    expect(page).to have_text("Round 1")
    expect(page).to have_text(I18n.t("arena.agent.buy"))
  end

  it "runs a Pro user's test again with other numbers, and shows what each one gave", :aggregate_failures do
    user.update!(plan: "pro")
    backtest = create(:arena_backtest, :own_rules, user: user, starts_on: Date.new(2025, 2, 3), ends_on: Date.new(2025, 3, 28))
    open_browser
    visit arena_backtest_path(backtest)

    click_button I18n.t("arena.settings_check.start")
    expect(page).to have_text("0 of 12 runs done")
    page.execute_script("document.querySelector('.arena-chart canvas').dataset.first = 'yes'; scrollTo(0, 500)")

    perform_enqueued_jobs
    within("#numbers") do
      expect(page).to have_css("tbody tr", count: 3)
      expect(page).to have_text("RSI, buy level 30")
      expect(page).to have_text("with 36")
    end
    expect(page.evaluate_script("scrollY")).to eq(500) # the reader stays where they were
    expect(page).to have_css(".arena-chart canvas[data-first]")
  end

  it "leads from a test of one asset to the well-known strategies tested on it", :aggregate_failures do
    long = { equity: [["2024-01-02", 100_000.0], ["2025-12-31", 120_000.0]], benchmark: [["2024-01-02", 100_000.0], ["2025-12-31", 130_000.0]] }
    %w[golden_cross breakout rsi_2].each { |key| create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", **long) }
    config = Arena::StrategyRegistry.config_for("custom_rules", Arena::Example.find("golden_cross", "SPY").config)
    visit arena_backtest_path(create(:arena_backtest, :own_rules, user: user, config: config, **long))

    within("#peers") do
      expect(page).to have_css("tbody tr", count: 5).and have_text("These rules $120,000")
      click_link "Breakout"
    end
    expect(page).to have_css("h1", text: "Breakout")
  end

  it "says whether a test on one asset did better than the same trades on random dates", :aggregate_failures do
    config = Arena::StrategyRegistry.config_for("custom_rules", Arena::Example.find("golden_cross", "SPY").config)
    visit arena_backtest_path(create(:arena_backtest, :own_rules, :often_right, user: user, config: config, random_beaten_pct: 96,
                                                                                random_low_value: 90_000, random_median_value: 101_000,
                                                                                random_high_value: 111_000))

    expect(page).to have_css("h2", text: "Skill or luck?").and have_text("did better in 96% of cases. Chance rarely does that well.")
  end

  context "with ten other versions of the strategy on the same asset" do
    let(:golden_cross) { Arena::Example.find("golden_cross", "SPY").config }
    let(:lucky) { { random_beaten_pct: 96, random_low_value: 90_000, random_median_value: 101_000, random_high_value: 111_000 } }
    let!(:origin) { version(10) }
    let(:tried) { "This is one of 11 versions you tested on the S&P 500 (SPY) over some or all of the same years." }

    def version(stop_loss, **attributes)
      config = Arena::StrategyRegistry.config_for("custom_rules", golden_cross.merge("stop_loss" => stop_loss))
      create(:arena_backtest, :own_rules, :often_right, user: user, config: config, **attributes)
    end

    def last_version(**attributes)
      9.times { |n| version(11 + n) }
      version(20, origin: origin, **attributes)
    end

    it "says how many were tried, and what luck alone gives the best of that many", :aggregate_failures do
      login_as(user, scope: :user)
      visit arena_backtest_path(last_version(**lucky))

      luck = "It did better than 96% of random dates. With no skill at all, the best of 11 versions would do that up to 37% of the time."
      expect(page).to have_css("#versions", text: "#{tried} #{luck}")
      expect(page).to have_css("section:has(#comparison) p", text: "#{tried} #{luck}")
      expect(page).to have_no_text("Among many versions tried on the same years")
    end

    it "tells whoever was sent the link, in French too", :aggregate_failures do
      backtest = last_version(**lucky)
      visit arena_backtest_path(backtest)
      expect(page).to have_css("#versions", text: "This is one of 11 versions its author tested on the S&P 500 (SPY)")

      login_as(create(:user, locale: "fr"), scope: :user)
      visit arena_backtest_path(backtest)
      expect(page).to have_css("#versions", text: "C'est l'une des 11 versions que son auteur a testées sur le S&P 500 (SPY), " \
                                                  "sur tout ou partie des mêmes années. Elle a fait mieux que 96 % des dates " \
                                                  "tirées au hasard. Sans aucun talent, la meilleure de 11 versions y " \
                                                  "arriverait dans 37 % des cas au plus.")
    end

    it "gives a result that random dates usually matched only the count beside the comparison", :aggregate_failures do
      login_as(user, scope: :user)
      visit arena_backtest_path(last_version(**lucky, random_beaten_pct: 40))

      expect(page).to have_css("#luck h2", text: "Skill or luck?")
      expect(page).to have_no_css("#versions")
      expect(page).to have_css("section:has(#comparison) p", text: "#{tried} Among many versions tried on the same years")
    end
  end

  context "with the last years kept for the end" do
    let(:rules) do
      rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value" }
      Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["L0"], "buy" => [rule.merge("comparator" => "is_below", "threshold" => 30)] })
    end
    let(:kept) do
      create(:arena_backtest, :own_rules, user: user, config: rules, starts_on: Date.new(2021, 3, 1), ends_on: Date.new(2022, 3, 28),
                                          kept_until: Date.new(2025, 3, 28))
    end

    before { seed_asset_values(create(:stock, symbol: "L0"), (Date.new(2021, 1, 4)..Date.new(2025, 3, 28)).select(&:on_weekday?)) }

    it "runs the rules on them once, from a button, and then gives the day it did", :aggregate_failures do
      login_as(user, scope: :user)
      visit arena_backtest_path(kept)
      expect(page).to have_css("#kept", text: "This test stops on March 28, 2022, and keeps the 3 years after it, up to March 28, 2025, for the end.")

      click_button "Run the rules on the last 3 years"
      expect(page).to have_text(I18n.t("arena.backtests.show.running"))
      shown = Arena::Backtest.find_by!(kept_for: kept)
      expect(page).to have_current_path(arena_backtest_path(shown))
      shown.update!(status: "succeeded", finished_at: Time.current, final_value: 120_000, total_return_pct: 20,
                    equity: [["2022-03-29", 100_000.0], ["2025-03-28", 120_000.0]])
      visit current_path
      expect(page).to have_css("#kept", text: "These are the 3 years that an earlier test of these rules kept for the end, from March 29, 2022 to " \
                                              "March 28, 2025. The rules were settled without them.")

      click_link "See the test that kept them"
      expect(page).to have_css("#kept", text: "You ran these rules on the 3 years kept for the end, up to March 28, 2025, on #{Date.current.strftime('%B %-d, %Y')}.")
      expect(page).to have_no_button("Run the rules on the last 3 years")
      expect(page).to have_link("See what they did", href: arena_backtest_path(shown))
    end

    it "tells whoever was sent the link, in French too, that they are not seen yet, or were seen first elsewhere", :aggregate_failures do
      visit arena_backtest_path(kept)
      expect(page).to have_css("#kept", text: "Its author hasn't run the rules on them yet.")
      expect(page).to have_no_button("Run the rules on the last 3 years")

      create(:arena_backtest, :own_rules, user: user, config: rules, starts_on: Date.new(2021, 3, 1), ends_on: Date.new(2025, 3, 28),
                                          finished_at: Time.zone.local(2026, 5, 4))
      login_as(create(:user, locale: "fr"), scope: :user)
      visit arena_backtest_path(kept)
      expect(page).to have_css("#kept p", exact_text: "Ce test s'arrête le 28 mars 2022 et garde pour la fin les 3 années " \
                                                      "suivantes, jusqu'au 28 mars 2025. Son auteur n'a pas encore lancé les règles sur ces années. " \
                                                      "Mais son auteur avait déjà vu ces actifs sur ces années : elles ne testent plus ces " \
                                                      "règles sur des cours jamais vus.")
    end

    it "shows whoever was sent the link neither the day of the run on them nor the way between the two tests", :aggregate_failures do
      shown = create(:arena_backtest, :own_rules, :succeeded, user: user, config: rules, kept_for: kept, starts_on: Date.new(2022, 3, 29),
                                                              ends_on: Date.new(2025, 3, 28), created_at: Time.zone.local(2026, 6, 1))
      visit arena_backtest_path(kept)
      expect(page).to have_css("#kept p", exact_text: "Its author has run these rules on the 3 years kept for the end, up to March 28, 2025.")

      visit arena_backtest_path(shown)
      expect(page).to have_css("#kept p", exact_text: "These 3 years, from March 29, 2022 to March 28, 2025, were kept for the " \
                                                      "end while the rules were settled.")
      expect(page).to have_no_link(href: arena_backtest_path(kept))
    end

    it "keeps them for the end of a copy of the test, and refuses one too short to keep them", :aggregate_failures do
      login_as(user, scope: :user)
      visit arena_backtest_path(kept)
      click_link "Change it and test again"
      expect(page).to have_checked_field("Keep the last 3 years for the end")
      expect(page).to have_field(I18n.t("arena.backtests.form.ends_on"), with: "2025-03-28")

      visit new_arena_backtest_path(strategy_key: "momentum_5d")
      expect(page).to have_unchecked_field("Keep the last 3 years for the end")
      check "Keep the last 3 years for the end"
      pick_window
      click_button I18n.t("arena.backtests.form.submit")
      expect(page).to have_text("Too short to keep the last 3 years for the end: start at least a year before them.")
      expect(page).to have_checked_field("Keep the last 3 years for the end")
    end
  end

  it "tests a strategy on the assets picked, starting from one asset's page", :aggregate_failures do
    open_browser
    visit instrument_path("S1")
    click_link "Test a strategy on it"
    expect(page).to have_text("Own S1 only while the price is above the average of the last 200 trading days.")
      .and have_css(".ts-control .item", text: "S1 (")

    # Before the picker, which takes the focus back 0.3 s after its last letter, and with it the keys typed elsewhere.
    fill_in "config[buy][0][compare_period]", with: "20"
    pick_window(Date.new(2025, 2, 3))

    picker = find_by_id("config_symbols-ts-control")
    expect(picker["aria-describedby"]).to eq(find("p", text: "Up to 10 stocks").native.dom_attribute("id"))
    picker.send_keys("S2")
    find(".ts-dropdown .option", text: "S2 (").click
    expect(page).to have_css("#config_symbols + .ts-wrapper .item", count: 2)
    expect(picker.value).to be_empty
    find(".ts-control .item[data-value='S1'] .remove").click
    click_button I18n.t("arena.backtests.form.submit")
    expect(page).to have_text("Can trade: S2")

    perform_enqueued_jobs
    visit current_path
    expect(page).to have_text(/((more|less) than (simply )?|as much as )holding S2/).and have_no_text("Equal split")
    expect(user.arena_backtests.last).to have_attributes(benchmark_symbol: "S2", config: a_hash_including("top_n" => 1))
  end

  it "tests rules with a stop-loss, a profit target and a trailing stop, which the result states", :aggregate_failures do
    open_browser
    visit instrument_path("S1")
    click_link "Test a strategy on it"
    fill_in "config[buy][0][compare_period]", with: "20"
    find("summary", text: "Add a stop-loss").click
    fill_in "Sell once it has lost (%)", with: "7.5"
    fill_in "Sell once it has gained (%)", with: "20"
    fill_in "Sell once it is down from its peak (%)", with: "15"
    pick_window(Date.new(2025, 2, 3))
    click_button I18n.t("arena.backtests.form.submit")

    expect(page).to have_text("Sells at the first close at least 7.5% below or 20% above the price paid")
      .and have_text("Sells at the first close 15% or more below its peak")
    expect(user.arena_backtests.last.config).to include("stop_loss" => 7.5, "take_profit" => 20.0, "trailing_stop" => 15.0)
  end

  it "folds the limits away, but not one that the browser refuses", :aggregate_failures do
    open_browser
    visit instrument_path("S1")
    click_link "Test a strategy on it"
    limits = find("summary", text: "Add a stop-loss")
    expect(page).to have_no_field("Sell once it has lost (%)")

    limits.click
    fill_in "Sell once it has lost (%)", with: "900"
    limits.click
    expect(page).to have_no_field("Sell once it has lost (%)")

    click_button I18n.t("arena.backtests.form.submit")
    expect(page).to have_field("Sell once it has lost (%)", with: "900")
  end

  it "shows the limits of a test that has one" do
    visit new_arena_backtest_path(template: "golden_cross", config: { stop_loss: 10 })

    expect(page).to have_field("Sell once it has lost (%)", with: "10")
  end

  it "changes a finished test, runs it again and shows what the change did", :aggregate_failures do
    open_browser
    run_backtest
    expect(page).to have_text(I18n.t("arena.backtests.show.running"))
    perform_enqueued_jobs
    visit current_path

    click_link "Change it and test again"
    expect(page).to have_text("Your result will be compared with the test you started from.")
    expect(page).to have_select(I18n.t("arena.backtests.form.horizon"), selected: I18n.t("arena.horizons.week"))
    expect(page).to have_field("config_momentum_5d_top_n", with: "2")
    fill_in "config_momentum_5d_top_n", with: "1"
    click_button I18n.t("arena.backtests.form.submit")
    expect(page).to have_text(I18n.t("arena.backtests.show.running"))
    perform_enqueued_jobs
    visit current_path

    expect(page).to have_text(/this test had \$[\d,]+ (more|less) than the one you started from/)
    expect(page).to have_css("#comparison tr", text: /Settings.*: 2.*: 1/)
    click_link "Before"
    expect(page).to have_no_css("#comparison")
  end

  it "links to backtests from the Arena" do
    driven_by(:rack_test)
    login_as(user, scope: :user)

    visit alpha_arena_path
    click_link I18n.t("arena.cta.try"), match: :first

    expect(page).to have_current_path(new_arena_backtest_path)
  end

  context "when the same backtest is asked for again" do
    it "opens the earlier run" do
      open_browser
      run_backtest
      expect(page).to have_text(I18n.t("arena.backtests.show.running"))
      first_run = current_path
      perform_enqueued_jobs

      run_backtest

      expect(page).to have_current_path(first_run)
      expect(page).to have_text(I18n.t("arena.backtests.flash.reopened"))
    end
  end

  it "prefills the form from an agent and hands a finished run to the agent form" do
    driven_by(:rack_test)
    agent = create(:arena_agent, strategy_key: "dog_of_week", horizon: "month", config: { "top_n" => 3, "lookback" => 7 })
    login_as(user, scope: :user)

    visit alpha_arena_agent_path(agent.slug)
    click_link I18n.t("arena.agent.backtest")

    expect(page).to have_css("h1", text: "Test “Dog Catcher”")
    expect(page).to have_select(I18n.t("arena.backtests.form.horizon"), selected: I18n.t("arena.horizons.month"))
    expect(page).to have_field("config_dog_of_week_lookback", with: "7")
  end

  describe "a strategy of the user's own" do
    before { open_browser }

    def row(side, position = 1)
      find("[aria-label='#{I18n.t("arena.rules.#{side}")} #{position}']")
    end

    def control(name)
      find("[aria-label='#{I18n.t(name)}']")
    end

    def choose_option(name, option)
      control(name).find(:option, option, exact: true).select_option
    end

    it "is written rule by rule, then run as one stretch, year by year" do
      visit new_arena_backtest_path
      within(row(:buy)) do
        choose_option("alerts.form.indicator", I18n.t("alerts.series.price"))
        choose_option("alerts.form.comparator", I18n.t("alerts.comparators.is_above"))
        choose_option("alerts.form.compare_indicator", I18n.t("assets.show.sma.title"))
        control("alerts.form.period").set(13)
      end
      within(row(:buy, 2)) do
        choose_option("alerts.form.indicator", I18n.t("assets.show.atr.title"))
        expect(control("alerts.form.period").value).to eq("14") # its usual one
        expect(control("alerts.form.threshold_value").value).to be_empty
        choose_option("alerts.form.comparator", I18n.t("alerts.comparators.is_above"))
        control("alerts.form.threshold_value").set(0)
      end
      within(row(:sell)) { choose_option("alerts.form.indicator", I18n.t("arena.rulebook.form.choose")) }
      fill_in "config_custom_rules_top_n", with: "2"
      pick_window(Date.new(2025, 2, 24))
      click_button I18n.t("arena.backtests.form.submit")
      expect(page).to have_text(I18n.t("arena.backtests.show.running"))

      perform_enqueued_jobs
      visit current_path

      backtest = user.arena_backtests.sole
      aggregate_failures do
        expect(backtest).to have_attributes(horizon: "continuous", display_status: "succeeded")
        expect(backtest.rulebook.buy.map { |rule| [rule.indicator_kind, rule.period] }).to eq([["sma", 13], ["atr", 14]])
        expect(page).to have_text("Buys when the price is above its 13-day average and ATR (14) is above 0")
        expect(page).to have_text(I18n.t("arena.backtests.years.title"))
        expect(page).to have_no_css("#rounds")
      end
    end

    it "points at a number of days it can't take, even in a rule folded away since", :aggregate_failures do
      visit new_arena_backtest_path
      within(row(:buy)) { control("alerts.form.period").set("") }
      click_button I18n.t("arena.backtests.form.submit")
      expect(page.evaluate_script("document.activeElement.name")).to eq("config[buy][0][compare_period]")

      within(row(:buy)) { control("alerts.form.period").set(20) }
      find("summary", text: I18n.t("arena.rulebook.form.another_buy"), match: :first).click
      within(row(:buy, 3)) do
        choose_option("alerts.form.indicator", I18n.t("assets.show.rsi.title"))
        control("alerts.form.period").set(112)
      end
      find("summary", text: I18n.t("arena.rulebook.form.another_buy")).click
      expect(page).to have_no_css("[aria-label='Buy rule 3']")
      click_button I18n.t("arena.backtests.form.submit")

      expect(page.evaluate_script("document.activeElement.name")).to eq("config[buy][2][period]")
      expect(page.evaluate_script("document.activeElement.validity.rangeOverflow")).to be(true)
    end

    it "stores no threshold for a row that compares with a series" do
      visit new_arena_backtest_path
      within(row(:buy)) do
        choose_option("alerts.form.indicator", I18n.t("alerts.series.price"))
        choose_option("alerts.form.comparator", I18n.t("alerts.comparators.is_above"))
        choose_option("alerts.form.compare_indicator", I18n.t("arena.rulebook.form.number"))
        control("alerts.form.threshold_value").set(30)
        choose_option("alerts.form.compare_indicator", I18n.t("assets.show.sma.title"))
        control("alerts.form.period").set(20)
      end
      within(row(:buy, 2)) { choose_option("alerts.form.indicator", I18n.t("arena.rulebook.form.choose")) }
      within(row(:sell)) { choose_option("alerts.form.indicator", I18n.t("arena.rulebook.form.choose")) }
      fill_in "config_custom_rules_top_n", with: "2"
      pick_window(Date.new(2025, 2, 24))
      click_button I18n.t("arena.backtests.form.submit")
      expect(page).to have_text(I18n.t("arena.backtests.show.running"))

      expect(user.arena_backtests.sole.config["buy"]).to eq(
        [{ "indicator_kind" => "sma", "period" => 20, "output" => "value", "comparator" => "is_below",
           "compare_kind" => "price" }]
      )
    end

    it "starts from an example" do
      visit new_arena_backtest_path
      expect(page).to have_no_link("Crypto trend")
      find("summary", text: "More examples").click
      click_link "Crypto trend"

      expect(page).to have_css(".category-pill[aria-current]", text: "Crypto trend")
      within(row(:buy)) do
        expect(control("alerts.form.indicator").value).to eq("price")
        expect(control("alerts.form.compare_indicator").value).to eq("ema")
        expect(control("alerts.form.period").value).to eq("50")
        expect(page).to have_no_css("[aria-label='#{I18n.t('alerts.form.threshold_value')}']")
      end
    end

    it "says what is wrong and keeps what was written" do
      visit new_arena_backtest_path
      within(row(:buy, 2)) do
        choose_option("alerts.form.comparator", I18n.t("alerts.comparators.crosses_above"))
        control("alerts.form.threshold_value").set(31)
      end
      within(row(:sell)) { choose_option("alerts.form.indicator", I18n.t("arena.rulebook.form.choose")) }
      click_button I18n.t("arena.backtests.form.submit")

      expect(page).to have_text("Add a sell rule")
      within(row(:buy, 2)) { expect(control("alerts.form.threshold_value").value).to eq("31") }
    end
  end

  it "tests one of the Arena's agents with other settings, those of that one alone", :aggregate_failures do
    visit new_arena_backtest_path
    find("summary", text: "More examples").click
    click_link "Mean Reverter"

    expect(page).to have_css("h1", text: "Test “Mean Reverter”").and have_text("Buys the most oversold assets")
    expect(page).to have_field("config_oversold_rsi_max_rsi").and have_no_field("config_momentum_5d_lookback")
    expect(page).to have_no_text("What to trade")
  end

  describe "the rules in French, whose names are the longest", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    def lines_per_rule(selector)
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll("#{selector}")].filter((rule) => rule.checkVisibility()).map((rule) =>
          new Set([...rule.querySelectorAll("select:not(.ts-hidden-accessible), input:not(.ts-control input), .ts-control")]
            .filter((el) => el.checkVisibility())
            .map((el) => Math.round(el.getBoundingClientRect().top))).size)
      JS
    end

    it "keeps each rule on one line on a computer" do
      emulate_width(1280)
      visit new_arena_backtest_path(locale: :fr, template: "dip_in_uptrend")

      expect(page).to have_field("config[buy][1][period]", with: "14")
      expect(lines_per_rule(".arena-rule")).to eq([1, 1, 1])
    end

    it "keeps the number beside its comparison on a phone" do
      emulate_width(360)
      visit new_arena_backtest_path(locale: :fr, template: "dip_in_uptrend")

      expect(page).to have_field("config[buy][1][period]", with: "14")
      expect(lines_per_rule(".arena-rule-target").uniq).to eq([1])
    end

    it "stays inside a narrow phone in a browser that sizes each list to its longest option" do
      emulate_width(320)
      visit new_arena_backtest_path(locale: :fr, template: "dip_in_uptrend")
      expect(page).to have_field("config[buy][1][period]", with: "14")

      page.execute_script(<<~JS)
        document.head.insertAdjacentHTML("beforeend",
          "<style>.arena-rule .form-select { field-sizing: fixed !important; max-width: 14.75rem !important }</style>")
      JS

      expect(page.evaluate_script(<<~JS)).to be_empty
        [...document.querySelectorAll(".arena-rule")].filter((rule) => rule.checkVisibility()).flatMap((rule) =>
          [...rule.querySelectorAll("select, input")].filter((el) => el.checkVisibility() &&
            el.getBoundingClientRect().right > rule.getBoundingClientRect().right + 1).map((el) => el.name))
      JS
    end
  end
end
