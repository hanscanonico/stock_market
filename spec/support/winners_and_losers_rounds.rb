# frozen_string_literal: true

module WinnersAndLosersRounds
  MONDAY = Date.new(2026, 11, 30)

  # A week's round of +agent+ that bought 10 shares of each asset of +closes+ on its first day at 100 and held them into
  # the next, which closed them at +closes+; it sold those in +sold+ then, at that close less +fee+.
  def sale_day(agent, closes, sold: [], model: "claude-opus-5-5", started_on: MONDAY, fee: 1)
    day = started_on + 1
    round = create(:arena_round, agent: agent, started_on: started_on, ends_on: started_on + 6, status: "settled")
    create(:arena_decision, agent: agent, as_of: day, model: model) if agent.strategy_key.start_with?("claude")
    closes.each do |symbol, close|
      asset = Asset.find_by(symbol: symbol) || create(:stock, symbol: symbol)
      closes_of(asset, started_on => 100, day => close)
      held(round, asset, started_on, (day if sold.include?(symbol)), close: Array(close)[1] || close, fee: fee)
    end
    round
  end

  # +closes+: { date => close, or [low, close, high] }
  def closes_of(asset, closes)
    closes.each do |date, prices|
      low, close, high = prices.is_a?(Array) ? prices : [prices] * 3
      Assets::Value.find_or_create_by!(asset: asset, date: date) do |bar|
        bar.assign_attributes(open: close, high: high, low: low, close: close, volume: 1000, dividends: 0,
                              stock_splits: 0)
      end
    end
  end

  private

  def held(round, asset, bought_on, sold_on, close:, fee:)
    create(:arena_position, round: round, asset: asset, shares: 10, entry_price: 100, entry_usd_price: 100,
                            entry_date: bought_on, entry_priced_on: bought_on, status: sold_on ? "closed" : "open",
                            exit_date: sold_on, exit_price: (close if sold_on))
    return if sold_on.nil?

    create(:arena_trade, round: round, asset: asset, side: "sell", executed_on: sold_on, fee: fee, price: close,
                         shares: 10, cash_delta: (10 * close) - fee)
  end
end

RSpec.configure { |config| config.include WinnersAndLosersRounds }
