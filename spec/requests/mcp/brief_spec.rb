# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The Arena's daily brief through MCP" do
  include ActiveSupport::Testing::TimeHelpers

  let(:token) { token_of(create(:user)) }
  let(:friday) { Date.new(2026, 12, 11) }

  before do
    travel_to(Time.utc(2026, 12, 13, 15))
    days = ((friday - 90)..friday).select(&:on_weekday?)
    seed_asset_values(create(:stock, symbol: "RISE", name: "Rising"), days) { |_date, i| { close: (100 * (1.01**i)).round(4) } }
    seed_asset_values(create(:index, symbol: "^FLAT", name: "Flat"), days[..-2]) { { close: 100 } }
  end

  it "gives the figures of each asset in percent, and the day of its close", :aggregate_failures do
    brief = ask("get_arena_brief")
    rising, flat = brief["assets"]

    expect(brief["as_of"]).to eq("2026-12-11")
    expect(rising).to include("symbol" => "RISE", "currency" => "USD", "category" => "stock", "close_of" => "2026-12-11", "daily_volatility_over_20_sessions_percent" => 0.0,
                              "change_percent" => { "1_session" => 1.0, "5_sessions" => 5.1, "20_sessions" => 22.02, "60_sessions" => 81.67 },
                              "rsi_over_14_sessions" => 100.0, "from_50_day_average_percent" => 26.3, "top_pick_of" => include("momentum_5d"))
    expect(flat).to include("symbol" => "^FLAT", "unit" => "points", "close" => 100.0, "close_of" => "2026-12-10", "from_50_day_average_percent" => 0.0)
    expect(flat).not_to have_key("currency")
  end

  it "lists what Claude's agents choose from that day, and says what each strategy behind it looks for", :aggregate_failures do
    seed_others
    shown = Arena::DecisionBriefService.call(agent: claude, as_of: friday).payload["candidates"]
    brief = ask("get_arena_brief")

    expect(brief["assets"].map { |asset| [asset["symbol"], asset["top_pick_of"].map { Arena::StrategyRegistry.label_for(it) }] })
      .to eq(shown.pluck("symbol", "flagged_by"))
    expect(brief["assets"].pluck("top_pick_of").uniq.size).to be > 3
    expect(brief["strategies"].keys).to include(*brief["assets"].flat_map { it["top_pick_of"] })
    expect(brief["strategies"]).to include("dog_of_week" => "Buys the biggest recent losers, betting that they bounce back.")
  end

  it "says nothing of the volatility of an asset with a single change", :aggregate_failures do
    seed_asset_values(create(:crypto, symbol: "NEW-USD"), [friday - 1, friday]) { |_date, i| { close: 1 + i, volume: 9_000_000 } }

    newcomer = ask("get_arena_brief")["assets"].find { |asset| asset["symbol"] == "NEW-USD" }

    expect(newcomer).to include("change_percent" => { "1_session" => 100.0 })
    expect(newcomer).not_to have_key("daily_volatility_over_20_sessions_percent")
  end

  context "with the next day's closes coming in, one market after the other" do
    before do
      travel_to(Time.utc(2026, 12, 15, 4))
      seed_asset_values(Asset.find_by_symbol("^FLAT"), [friday + 3]) { { close: 120 } }
      create(:arena_snapshot, round: create(:arena_round, agent: claude), date: friday)
      create(:arena_snapshot, round: create(:arena_round, agent: create(:arena_agent)), date: friday + 3)
    end

    it "keeps to the last day that Claude's agents were shown, whatever day another agent started on", :aggregate_failures do
      brief = ask("get_arena_brief")

      expect(brief["as_of"]).to eq("2026-12-11")
      expect(brief["assets"].pluck("close_of")).to all(be <= "2026-12-11")
    end
  end

  context "with answers kept" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      allow(Arena::ShortlistService).to receive(:call).and_call_original
      seed_asset_values(create(:asset, symbol: "GC=F", name: "Gold", assetable: build(:assets_commodity)), [friday - 1, friday])
    end

    def gold(brief) = brief["assets"].find { |asset| asset["symbol"] == "GC=F" }["name"]

    it "reads the market once a day in each language", :aggregate_failures do
      french = token_of(create(:user, locale: "fr"))
      names = [token, token, french].map { |secret| gold(ask("get_arena_brief", token: secret)) }

      expect(names).to eq(%w[Gold Gold Or])
      expect(Arena::ShortlistService).to have_received(:call).twice

      create(:arena_snapshot, round: create(:arena_round, agent: claude), date: friday + 1)
      expect(ask("get_arena_brief")["as_of"]).to eq("2026-12-12")
      expect(Arena::ShortlistService).to have_received(:call).exactly(3).times
    end
  end

  def claude = @claude ||= create(:arena_agent, strategy_key: "claude_opus", horizon: "week")

  # Enough of them for the strategies to disagree.
  def seed_others
    days = ((friday - 60)..friday).select(&:on_weekday?)
    8.times do |n|
      seed_asset_values(create(:stock, symbol: "S#{n}"), days) do |_date, i|
        { close: (100 * ((1 + ((n - 4) * 0.004))**i) * (1 + ((i % (n + 2)) * 0.01))).round(4), volume: 1_000 * ((n * 7) % 8) }
      end
    end
  end
end
