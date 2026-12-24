# frozen_string_literal: true

# A week under way on a Wednesday at noon in New York, valued at Tuesday's closes: Steady is ahead of Bold.
RSpec.shared_context "with a board under way" do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 12, 21) }
  let(:tuesday) { Date.new(2026, 12, 22) }
  let!(:spy) { priced(:etf, "SPY", 500, 510) }
  let!(:bold_stock) { priced(:stock, "BOLD", 100, 101) }
  let!(:steady_stock) { priced(:stock, "STDY", 100, 104) }
  let!(:bold) { board_round("Bold", bold_stock) }
  let!(:steady) { board_round("Steady", steady_stock) }

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def priced(type, symbol, *closes)
    asset = create(type, symbol: symbol, name: "#{symbol} Inc.", currency: "USD")
    seed_asset_values(asset, [monday, tuesday]) { |_date, i| { close: closes[i] } }
    asset.tap(&:refresh_price_cache!)
  end

  def board_round(name, asset, **attributes)
    agent = create(:arena_agent, horizon: "week", name: name, slug: name.downcase)
    round = create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 6, cash_balance: 0, **attributes)
    create(:arena_position, round: round, asset: asset, shares: 1000, entry_price: 100, entry_date: monday)
    value_round(round, on: tuesday)
    round
  end

  def publish_board(bold: 120.0, steady: 99.0, index: 505.0)
    publish(live_quote("BOLD", price: bold, previous_close: 101.0), live_quote("STDY", price: steady, previous_close: 104.0),
            live_quote("SPY", price: index, previous_close: 510.0))
  end
end
