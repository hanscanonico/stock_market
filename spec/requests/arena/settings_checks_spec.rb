# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::SettingsChecks" do
  let(:owner) { create(:user, :pro) }
  let(:backtest) { create(:arena_backtest, :own_rules, user: owner) }

  def section = response.parsed_body.at_css("#numbers")

  it "starts the check of a Pro user's own test, which its page then follows", :aggregate_failures do
    sign_in owner

    expect { post arena_backtest_settings_check_path(backtest) }.to have_enqueued_job(Arena::SettingsCheckJob)
    expect(response).to redirect_to(arena_backtest_path(backtest, anchor: "numbers"))
    follow_redirect!
    expect(section.text).to include("0 of 12 runs done")
    expect(response.body).to include("turbo-cable-stream-source")
  end

  it "says so while another check of theirs runs" do
    create(:arena_settings_check, backtest: create(:arena_backtest, :own_rules, user: owner))
    sign_in owner

    post arena_backtest_settings_check_path(backtest)

    expect(flash[:alert]).to eq("This check can't start now. If you have another one running, wait until it ends.")
  end

  it "sends the free plan to the pricing page, from the button and from the address", :aggregate_failures do
    owner.update!(plan: "free")
    sign_in owner

    get arena_backtest_path(backtest)
    expect(section.at_css("a")["href"]).to eq(new_subscription_path)
    expect { post arena_backtest_settings_check_path(backtest) }.not_to have_enqueued_job
    expect(response).to redirect_to(new_subscription_path)
  end

  it "starts nothing on someone else's test" do
    sign_in create(:user, :pro)

    post arena_backtest_settings_check_path(backtest)

    expect(response).to have_http_status(:not_found)
  end

  it "shows a finished check to anyone with the link, in either language", :aggregate_failures do
    create(:arena_settings_check, :succeeded, backtest: backtest)
    get arena_backtest_path(backtest)

    expect(section.text.squish).to include(
      "turned $100,000 into $110,000. With one number changed, it ended between $90,000 and $130,000.",
      "5 of the 11 versions did better.", "RSI, sell level 90 $90,000 with 72 (-18.18%)", "$120,000 with 99 (+9.09%) —", "A dash marks"
    )
    get arena_backtest_path(backtest), headers: { "Accept-Language" => "fr" }
    expect(section.text.squish).to include("RSI, seuil de vente 90", "avec 99 (+9,09 %)")
  end

  it "explains no dash in a check where every change stayed within range", :aggregate_failures do
    sell = backtest.config["sell"].map { |rule| rule.merge("threshold" => 70) }
    backtest.update!(config: backtest.config.merge("sell" => sell))
    create(:arena_settings_check, :succeeded, backtest: backtest)
    get arena_backtest_path(backtest)

    expect(section.text.squish).to include("of the 12 versions did better", "with 84 (+18.18%)")
    expect(section.text).not_to include("A dash marks", "older prices")
  end

  it "shows visitors nothing before there is a result, and no offer on a test without numbers", :aggregate_failures do
    get arena_backtest_path(backtest)
    expect(section).to be_nil

    sign_in owner
    get arena_backtest_path(create(:arena_backtest, :succeeded, user: owner))
    expect(section).to be_nil
  end

  it "tells the owner of a long test to pick a few assets" do
    backtest.update!(started_at: backtest.finished_at - 3.minutes)
    sign_in owner

    get arena_backtest_path(backtest)

    expect(section.text).to include("run this test 12 more times", "it would take too long")
    expect(section.at_css("form")).to be_nil
  end

  it "shows a tiny level in full" do
    macd = { "indicator_kind" => "macd", "output" => "macd", "comparator" => "is_above", "threshold" => 0.0005 }
    backtest.update!(config: backtest.config.merge("buy" => [macd], "sell" => []))
    create(:arena_settings_check, :succeeded, backtest: backtest)

    get arena_backtest_path(backtest)

    expect(section.text.squish).to include("buy level 0.0005", "with 0.00045", "with 0.00055")
  end

  it "moves the numbers of a rotation by one or two, and says so in its columns", :aggregate_failures do
    config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[XLE XLF XLK XLU], "top_n" => 2, "months" => 6, "refuge" => "cash" })
    backtest.update!(strategy_key: "rotation", config: config)
    create(:arena_settings_check, :succeeded, backtest: backtest)
    get arena_backtest_path(backtest)

    expect(section.css("thead th").map(&:text)).to eq(["Number in the rules", "-2", "-1", "+1", "+2"])
    expect(section.css("tbody tr").map { |row| row.text.squish }).to match(
      [/\AAssets held, 2 — \$100,000 with 1 .* \$120,000 with 3 .* \$130,000 with 4/,
       /\AMonths compared, 6 \$90,000 with 4 .* \$100,000 with 5 .* \$120,000 with 7 .* \$130,000 with 8/]
    )
    get arena_backtest_path(backtest), headers: { "Accept-Language" => "fr" }
    expect(section.css("tbody th").map(&:text)).to eq(["Actifs détenus, 2", "Mois comparés, 6"])
  end

  context "with versions that needed older prices than there were" do
    # The test itself could start on its first day, and each version +waits+ days later.
    def finished(waits)
      backtest.update!(starts_on: Date.new(2023, 5, 1), data_through: Date.new(2025, 4, 30))
      check = create(:arena_settings_check, backtest: backtest, status: "succeeded")
      check.missing.each_with_index do |(setting, step), index|
        wait = index.zero? ? 0 : waits[(index - 1) % waits.size]
        check.add(setting, step, 100_000, ready_on: (backtest.starts_on + wait if wait))
      end
      get arena_backtest_path(backtest)
    end

    it "marks those left out, and says how long the others waited in cash", :aggregate_failures do
      finished([15, 14, 0, nil])

      expect(section.at_css("tbody tr").text.squish).to match(/\ARSI, 14 days — \$100,000 with 13 .* \$100,000 with 15 [^$]* —\z/)
      expect(section.text.squish).to include("partly in cash for up to 14 days.", "A dash marks a version that can't be compared")
    end

    it "says so once none is left to compare, without offering the check again", :aggregate_failures do
      sign_in owner
      finished([15])

      expect(section.text.squish).to include("No other number can be compared", "Start the test later")
      expect(section.at_css("form, table")).to be_nil
    end
  end

  it "names the limits in percent" do
    backtest.update!(config: backtest.config.merge("stop_loss" => 7.5))
    create(:arena_settings_check, :succeeded, backtest: backtest)

    get arena_backtest_path(backtest)

    expect(section.text.squish).to include("Stop-loss, 7.5% $90,000 with 6%", "with 6.75%")
  end
end
