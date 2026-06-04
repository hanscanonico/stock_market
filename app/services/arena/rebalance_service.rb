# frozen_string_literal: true

module Arena
  # Moves a round's basket toward the strategy's top-N picks: sell positions that
  # dropped out, buy new entrants with available cash (equal-weight), all
  # fee-adjusted. Naturally idempotent per (round, date) — re-running with the
  # same data leaves membership unchanged, so no trades occur.
  class RebalanceService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
      @agent = round.agent
    end

    def call
      target = ScoringService.call(agent: @agent, as_of: @on).pluck(:asset)
      target_ids = target.map(&:id)
      open_positions = @round.positions.status_open.includes(:asset).to_a
      held_ids = open_positions.map(&:asset_id)

      sell(open_positions.reject { |position| target_ids.include?(position.asset_id) })
      buy(target.reject { |asset| held_ids.include?(asset.id) })

      SnapshotService.call(round: @round, on: @on)
    end

    private

    def sell(positions)
      positions.each do |position|
        close = price_on(position.asset)
        next if close.nil?

        result = FeeSchedule.sell(shares: position.shares, close: close, fees: fees_for(position.asset))
        position.update!(status: "closed", exit_price: close, exit_date: @on)
        record_trade(cash_delta: result.proceeds, fee: result.fee)
      end
    end

    def buy(assets)
      return if assets.empty?

      cash = (@round.cash_balance || 0).to_d
      return if cash <= 0

      per = cash / assets.size
      weight = (1.0 / [assets.size, 1].max).round(4)
      assets.each do |asset|
        close = price_on(asset)
        next if close.nil? || close.to_d.zero?

        result = FeeSchedule.buy(cash: per, close: close, fees: fees_for(asset))
        @round.positions.create!(asset: asset, shares: result.shares, entry_price: close,
                                 entry_date: @on, weight: weight, status: "open")
        record_trade(cash_delta: -result.cost, fee: result.fee)
      end
    end

    def record_trade(cash_delta:, fee:)
      @round.update!(
        cash_balance: (@round.cash_balance || 0) + cash_delta,
        fees_paid: @round.fees_paid + fee,
        trades_count: @round.trades_count + 1
      )
    end

    def fees_for(asset)
      return FeeSchedule::FRICTIONLESS if @agent.config["frictionless"]

      FeeSchedule.for(asset.category)
    end

    def price_on(asset)
      Assets::Value.where(asset_id: asset.id, date: ..@on).order(date: :desc).first&.close
    end
  end
end
