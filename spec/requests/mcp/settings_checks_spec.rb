# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Checking the settings of a backtest through MCP" do
  let(:user) { create(:user, :pro) }
  let(:token) { token_of(user) }
  let(:backtest) { create(:arena_backtest, :own_rules, user: user) }

  def check(test = backtest) = ask("check_backtest_settings", id: test.token)
  def read = ask("get_backtest", id: backtest.token)["with_one_number_changed"]
  def refusal(test = backtest) = refusal_of("check_backtest_settings", id: test.token)

  it "starts the check, tells how far it is, and starts none twice", :aggregate_failures do
    expect(read).to be_nil
    started = nil
    expect { started = check }.to have_enqueued_job(Arena::SettingsCheckJob).once

    expect(started).to eq("id" => backtest.token, "with_one_number_changed" => { "status" => "running", "runs_done" => 0, "runs" => 12 })
    expect(read).to eq(started["with_one_number_changed"])
    expect { expect(check).to eq(started) }.not_to have_enqueued_job
  end

  it "gives a finished check in the words of the page, with each number tried", :aggregate_failures do
    create(:arena_settings_check, :succeeded, backtest: backtest)
    found = read
    get arena_backtest_path(backtest)
    section = response.parsed_body.at_css("#numbers").text.squish

    expect(found["verdict"]).to eq("With its own numbers, the strategy turned $100,000 into $110,000. With one number changed, it ended between $90,000 and $130,000. 5 of the 11 versions did better.")
    expect(section).to include(found["verdict"], found["keep_in_mind"].first)
    expect(found["versions"]).to include("number" => "RSI, sell level 90",
                                         "tried" => [{ "changed_to" => 72, "ended_with_usd" => 90_000 }, { "changed_to" => 81, "ended_with_usd" => 100_000 },
                                                     { "changed_to" => 99, "ended_with_usd" => 120_000 }])
    expect(found["keep_in_mind"]).to match([start_with("Every version was run again"), start_with("Changes that aren't listed can't be compared")])
    expect { expect(check["with_one_number_changed"]).to eq(found) }.not_to have_enqueued_job
  end

  it "speaks of no change left out once each was tried" do
    backtest.update!(config: Arena::StrategyRegistry.config_for("custom_rules", Arena::RuleTemplate.find("rsi_30_70").config))
    create(:arena_settings_check, :succeeded, backtest: backtest)

    expect(read["keep_in_mind"]).to match([start_with("Every version was run again")])
  end

  it "says how long some versions waited for their prices, as the page does" do
    config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[XLE XLF XLK XLU], "top_n" => 3, "months" => 6 })
    backtest.update!(strategy_key: "rotation", config: config, starts_on: Date.new(2020, 1, 2), ends_on: Date.new(2024, 12, 31), data_through: Date.new(2024, 12, 31))
    late = create(:arena_settings_check, backtest: backtest, status: "succeeded")
    late.missing.each { |setting, step| late.add(setting, step, 110_000, ready_on: backtest.starts_on + step.to_i.abs) }

    expect(read["keep_in_mind"]).to include("Some versions needed older prices than there were on the first day: they stayed at least partly in cash for up to 20 days.")
  end

  it "refuses the free plan with the address of the prices, and starts nothing", :aggregate_failures do
    user.update!(plan: "free")

    expect { expect(refusal).to eq("No check was started: it takes Pro (http://www.example.com/pricing).") }.not_to have_enqueued_job
    create(:arena_settings_check, :succeeded, backtest: backtest)
    expect(read["verdict"]).to include("5 of the 11 versions did better.")
  end

  it "says why a test can't be checked", :aggregate_failures do
    house, unfinished = [%i[arena_backtest succeeded], %i[arena_backtest]].map { |kind| create(*kind, user: user) }
    expect(refusal(house)).to include("this strategy has no number that the check can change")
    expect(refusal(unfinished)).to start_with("This backtest isn't finished.")

    backtest.update!(started_at: backtest.finished_at - 3.minutes)
    user.update!(plan: "free")
    expect(refusal).to include("run this test 12 more times", "it would take too long")
    expect(read).to be_nil
  end

  it "waits for the check of another test to end, and leaves alone the tests of others", :aggregate_failures do
    create(:arena_settings_check, backtest: create(:arena_backtest, :own_rules, user: user))
    expect(refusal).to start_with("No check was started: another of the user's backtests is being checked.")

    expect(check(create(:arena_backtest, :own_rules))).to start_with("The user has no backtest with the id")
  end

  it "answers a French account in French" do
    user.update!(locale: "fr", plan: "free")

    expect(refusal).to include("elle est réservée à Pro (http://www.example.com/fr/pricing)")
  end
end
