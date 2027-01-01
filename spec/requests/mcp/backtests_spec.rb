# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reading backtests through MCP" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:token) { token_of(user) }

  def read(backtest) = ask("get_backtest", id: backtest.token)

  # Two years of a strategy that ended behind its own assets, simply held.
  def mix(**attributes)
    create(:arena_backtest, :own_rules, user: user, starts_on: Date.new(2023, 1, 2), ends_on: Date.new(2024, 12, 31),
                                        final_value: 200_000, total_return_pct: 100, fees_paid: 1234.5,
                                        equity: [["2023-01-02", 100_000.0], ["2023-06-30", 80_000.0], ["2023-12-29", 125_000.0], ["2024-12-31", 200_000.0]],
                                        benchmark_symbol: "SPY", benchmark_return_pct: 50,
                                        benchmark: [["2023-01-02", 100_000.0], ["2023-12-29", 120_000.0], ["2024-12-31", 150_000.0]],
                                        even_split_size: 4,
                                        even_split: [["2023-01-02", 100_000.0], ["2023-06-30", 70_000.0], ["2023-12-29", 90_000.0], ["2024-12-31", 260_000.0]],
                                        late_starts: [["2023-01-09", 150_000.0], ["2023-01-30", 210_000.0]], **attributes)
  end

  def sentences_on_page(backtest, selector = "#outcome h2, .arena-verdict-fall, .arena-verdict-check, #luck h2 + p")
    get arena_backtest_path(token: backtest.token)
    response.parsed_body.css(selector).map { |node| node.text.squish }
  end

  it "says first what the result is worth, in the words of the page", :aggregate_failures do
    verdict = read(backtest = mix)["verdict"]

    expect(verdict[0]).to eq("$100,000 became $200,000: $50,000 more than holding the S&P 500 (SPY), which became $150,000.")
    expect(verdict[1]).to eq("It fell more on the way: down 20% from a high at worst, against 0% for holding the S&P 500 (SPY).")
    expect(verdict[2]).to start_with("An equal split across every asset on its list, renewed each year, gave $260,000.")
                      .and(end_with("The equal split's worst drop from a high was 30%."))
    expect(verdict[3]).to eq("Started up to 28 days later, the same rules ended between $150,000 and $210,000. " \
                             "Once out of 2, that was more than holding the S&P 500 (SPY) from the same day. " \
                             "A range that wide, for so small a change of dates, shows how much luck is in the result.")
    expect(verdict).to eq(sentences_on_page(backtest))
  end

  it "sets a test that made less and fell less beside the mix that fell as much, in the figures and words of the page", :aggregate_failures do
    backtest = create(:arena_backtest, :calmer, user: user)
    answer = read(backtest)

    said = answer["compared_with_a_mix_that_fell_as_much"]
    expect(said.except("says")).to eq("percent_in_benchmark" => 40, "return_percent" => 8.4, "return_percent_a_year" => 4.11,
                                      "largest_fall_percent" => -20.0, "ended_with_usd" => 108_400.0)
    expect(said["says"]).to start_with("With 40% in the S&P 500 (SPY) and the rest in cash").and(end_with("a yardstick, not advice."))
    expect(answer["verdict"]).to include(said["says"])
    expect(answer["verdict"]).to eq(sentences_on_page(backtest))
    expect(ask("compare_backtests", ids: [backtest.token, create(:arena_backtest, :calmer, user: user).token])["backtests"])
      .to all(include("compared_with_a_mix_that_fell_as_much" => said))
  end

  it "says which of its assets the strategy had to do without at first, as the page does", :aggregate_failures do
    verdict = read(backtest = mix(late_assets: [["NEWER", "2023-05-02"]]))["verdict"]

    expect(verdict[3]).to end_with("NEWER until May 2, 2023.")
    expect(verdict).to eq(sentences_on_page(backtest))
  end

  it "puts the result next to holding the benchmark and to its own assets split equally, year by year", :aggregate_failures do
    answer = read(mix(closed_trades_count: 5, winning_trades_count: 4, average_win_pct: 21, average_loss_pct: -3))

    expect(answer["result"]).to include("return_percent" => 100.0, "return_percent_a_year" => 41.52, "largest_fall_percent" => -20.0, "started_with_usd" => 100_000.0,
                                        "ended_with_usd" => 200_000.0, "costs_paid_usd" => 1234.5, "trades_closed" => 5, "trades_won" => 4, "average_gain_percent" => 21.0, "average_loss_percent" => -3.0)
    expect(answer["result"]).not_to have_key("rounds")
    expect(answer["compared_with_holding"]).to eq("symbol" => "SPY", "return_percent" => 50.0, "return_percent_a_year" => 22.53, "largest_fall_percent" => 0.0)
    expect(answer["compared_with_equal_split"]).to eq("assets" => 4, "return_percent" => 160.0, "return_percent_a_year" => 61.4, "largest_fall_percent" => -30.0)
    expect(answer["years"]).to eq([{ "year" => 2024, "to" => "2024-12-31", "return_percent" => 60.0, "holding_percent" => 25.0 },
                                   { "year" => 2023, "from" => "2023-01-02", "return_percent" => 25.0, "holding_percent" => 20.0 }])
    expect(answer["keep_in_mind"].join(" ")).to include("Companies that went bust are missing", "money waiting in cash earns nothing")
  end

  it "gives no average over four closed trades" do
    expect(read(mix(closed_trades_count: 4, winning_trades_count: 4, average_win_pct: 21))["result"].keys.grep(/average/)).to be_empty
  end

  it "says how often a test on one asset did better than random dates, without an equal split of one", :aggregate_failures do
    backtest = mix(even_split_size: 1, days_invested_pct: 62.5, closed_trades_count: 30, winning_trades_count: 9,
                   random_beaten_pct: 82.6, random_low_value: 90_000, random_median_value: 140_000, random_high_value: 230_000)
    answer = read(backtest)

    expect(answer["verdict"].last).to include("did better in 82% of cases. That isn't enough to rule out chance")
    expect(answer["verdict"]).to eq(sentences_on_page(backtest))
    expect(answer["result"]).to include("days_invested_percent" => 62.5)
    expect(answer).not_to have_key("compared_with_equal_split")
  end

  it "says how many versions the user tried, and what luck alone gives the best of that many, as the page does", :aggregate_failures do
    create(:etf, symbol: "SPY", asset_values_count: 2)
    lucky = { closed_trades_count: 30, winning_trades_count: 9, random_beaten_pct: 96, random_low_value: 90_000,
              random_median_value: 140_000, random_high_value: 230_000 }
    config = ->(stop_loss) { Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["SPY"], "stop_loss" => stop_loss, **Arena::Example.find("golden_cross", "SPY").config.slice("buy") }) }
    mix(config: config.call(10))
    backtest = mix(config: config.call(12), **lucky)

    sign_in user
    expect(read(backtest)["versions_tried"])
      .to eq("This is one of 2 versions you tested on the S&P 500 (SPY) over some or all of the same years. " \
             "It did better than 96% of random dates. With no skill at all, the best of 2 versions would do that up to 9% of the time.")
      .and eq(sentences_on_page(backtest, "#versions").sole)
  end

  it "says which years a test kept for the end, and shows nothing of them", :aggregate_failures do
    answer = read(mix(kept_until: Date.new(2027, 12, 31)))

    expect(answer).to include("to" => "2024-12-31", "years_kept_for_the_end" => start_with("This test stops on December 31, 2024, and keeps the 3 years after it"))
    expect(answer["years"].pluck("year").max).to eq(2024)
  end

  it "says why nothing is compared, and what was skipped", :aggregate_failures do
    answer = read(backtest = mix(benchmark: [], benchmark_return_pct: nil, late_starts: [], skips: { "stale_price" => 2 }))
    get arena_backtest_path(token: backtest.token)

    expect(answer["verdict"]).to all(satisfy { |sentence| main_text.include?(sentence) })
    expect(answer["verdict"]).to eq(["SPY has no price on January 2, 2023, so this run has no benchmark.", "2 trades were skipped for a missing or implausible price."])
    expect(answer).not_to have_key("compared_with_holding")
  end

  it "tells a run in rounds by its rounds", :aggregate_failures do
    few, enough = [3, 12].map { |count| read(create(:arena_backtest, :succeeded, user: user, rounds_count: count, average_round_pct: 1.5))["result"] }

    expect(few["rounds"]).to eq("counted" => 3, "best_percent" => 6.0, "worst_percent" => -1.0)
    expect(few.keys.grep(/closed|won/)).to be_empty
    expect(enough["rounds"]).to include("counted" => 12, "won" => 2, "average_percent" => 1.5)
  end

  it "says that a run isn't finished, or that it failed, without a result", :aggregate_failures do
    { "queued" => "isn't finished", "running" => "isn't finished", "failed" => "This test failed" }.each do |status, note|
      answer = read(create(:arena_backtest, user: user, status: status))

      expect(answer).to include("status" => status, "note" => a_string_including(note))
      expect(answer.keys & %w[result verdict]).to be_empty
    end
    expect(read(create(:arena_backtest, user: user, status: "running", started_at: 1.day.ago))).to include("status" => "failed")
  end

  it "finds the user's own backtests alone", :aggregate_failures do
    [create(:arena_backtest, :succeeded).token, "nope"].each do |id|
      expect(ask("get_backtest", id: id)).to eq("The user has no backtest with the id \"#{id}\". list_backtests gives the ids.")
    end
  end

  it "lists them newest first with what tells them apart, and the id that get_backtest takes", :aggregate_failures do
    old = travel_to(1.day.ago) { mix }
    create(:arena_backtest, user: user, status: "running")
    listed = ask("list_backtests")["backtests"]

    expect(listed.pluck("status")).to eq(%w[running succeeded])
    expect(listed.last).to include("id" => old.token, "return_percent" => 100.0, "compared_with_holding" => { "symbol" => "SPY", "return_percent" => 50.0 })
    expect(listed.last.keys & %w[verdict result years page]).to be_empty
    expect(listed.first.keys & %w[return_percent compared_with_holding]).to be_empty
  end

  it "lists the 20 newest at most, and says so", :aggregate_failures do
    tests = (1..21).map { |day| travel_to(day.days.ago) { create(:arena_backtest, :succeeded, user: user) } }
    answer = ask("list_backtests")

    expect(answer).to include("total" => 21, "note" => "Only the first 20 are listed.")
    expect(answer["backtests"].pluck("id")).to eq(tests.first(20).map(&:token))
  end

  it "saves one under a name, which tells it apart from then on", :aggregate_failures do
    test = mix
    create(:arena_backtest, :succeeded, user: user)
    saved = ask("save_backtest", id: test.token, name: "  RSI  under 30 ")

    expect(saved["saved"]).to include("id" => test.token, "name" => "RSI under 30")
    expect(saved["list"]).to end_with("/alpha-arena/backtests")
    expect(read(test)["name"]).to eq("RSI under 30")
    expect(ask("list_backtests")["backtests"].pluck("name")).to eq([nil, "RSI under 30"])
    expect(ask("list_backtests", saved_only: true)).to include("total" => 1).and(satisfy { |answer| answer["backtests"].pluck("id") == [test.token] })
  end

  it "names no one else's, and none without a word or with too many", :aggregate_failures do
    test = mix
    expect(ask("save_backtest", id: create(:arena_backtest, :succeeded).token, name: "Mine")).to start_with("The user has no backtest with the id")

    expect(refusal_of("save_backtest", id: test.token, name: "  ")).to include("name")
    expect(refusal_of("save_backtest", id: test.token, name: "a" * 81)).to include("name")
    expect(test.reload.name).to be_nil
  end

  it "says nothing of the fall of a split that is priced once a week", :aggregate_failures do
    answer = read(mix(even_split: [["2023-01-02", 100_000.0], ["2024-12-31", 260_000.0]]))

    expect(answer["verdict"].join).to include("equal split").and(satisfy { |verdict| verdict.exclude?("worst drop") })
    expect(answer["compared_with_equal_split"]).not_to have_key("largest_fall_percent")
  end

  it "says nothing of equal parts for a test that has none" do
    expect(read(mix(even_split: [], even_split_size: nil))["verdict"].join).not_to include("equal")
  end

  it "tells the French account the same in French", :aggregate_failures do
    user.update!(locale: "fr")
    answer = read(mix)

    first, fall, split = answer["verdict"].map { |sentence| sentence.gsub(/[[:space:]]/, " ") }
    expect(first).to start_with("100 000 $ sont devenus 200 000 $ : 50 000 $ de plus")
    expect(fall).to eq("En chemin, la baisse a été plus forte : 20 % au pire depuis un sommet, contre 0 % en gardant le S&P 500 (SPY).")
    expect(split).to end_with("La plus forte baisse de la répartition égale depuis un sommet est de 30 %.")
    expect(answer["keep_in_mind"].last).to include("l'argent en attente ne rapporte rien")
    expect(answer.to_json).not_to match(/&#?\w+;|translation missing/i)
  end
end
