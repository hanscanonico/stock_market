# frozen_string_literal: true

module Arena
  # What a run's closed trades made after costs, and the share of days a run on one asset held it.
  TradeRecord = Data.define(:closed_trades_count, :winning_trades_count, :average_win_pct, :average_loss_pct,
                            :days_invested_pct) do
    # +trades+ are Replay::TradeResult in order: on each asset a buy, then the sale of all of it.
    # +days+ is the run's first and last day, for a run that can hold a single asset.
    def self.of(trades, days: nil)
      wins, losses = returns(trades).partition(&:positive?)
      new(closed_trades_count: wins.size + losses.size, winning_trades_count: wins.size,
          average_win_pct: average(wins), average_loss_pct: average(losses),
          days_invested_pct: (share_held(trades, *days) if days))
    end

    def self.returns(trades)
      pairs = trades.group_by(&:asset_id).values.flat_map { |own| own.each_slice(2).to_a }
      sold = pairs.select { |buy, sale| sale && buy.cash_delta.nonzero? }
      sold.map { |buy, sale| (sale.cash_delta + buy.cash_delta) * 100 / -buy.cash_delta }
    end

    def self.average(returns) = returns.any? ? (returns.sum / returns.size).round(4) : nil

    def self.share_held(trades, first_day, last_day)
      return unless last_day > first_day

      held = trades.each_slice(2).sum { |buy, sale| (sale&.executed_on || last_day) - buy.executed_on }
      (held * 100 / (last_day - first_day)).to_d(10).round(4)
    end
    private_class_method :returns, :average, :share_held

    def any? = closed_trades_count.positive?

    # A rate over a handful of trades misleads, as over a handful of rounds.
    def enough? = closed_trades_count >= Backtest::MIN_CLOSED_TRADES

    def win_rate_pct = winning_trades_count * 100.0 / closed_trades_count
  end
end
