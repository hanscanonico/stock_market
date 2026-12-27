# frozen_string_literal: true

module Arena
  # What a Claude agent sees for one decision: the shortlist, with its holdings, and its portfolio context.
  class DecisionBriefService
    include Callable

    Brief = Data.define(:payload, :assets_by_symbol, :max_picks)

    def initialize(agent:, as_of:)
      @agent = agent
      @as_of = as_of
    end

    def call
      candidates = ShortlistService.call(as_of: @as_of, also: held_assets)
      rows = candidates.map do |asset, row|
        analysts = row["flagged_by"].map { |key| StrategyRegistry.fetch(key).label }
        { **row, "flagged_by" => analysts, "holding" => holding_row(asset, row["last_close"]) }
      end
      Brief.new(payload: { "portfolio" => portfolio(candidates.keys), "candidates" => rows },
                assets_by_symbol: candidates.keys.index_by(&:symbol), max_picks: max_picks)
    end

    private

    def holding_row(asset, close)
      position = open_positions.find { |pos| pos.asset_id == asset.id }
      return if position.nil?

      entry = position.entry_price.to_f
      { "entry_price" => entry, "entry_date" => position.entry_date.iso8601,
        "unrealized_return" => entry.zero? || close.nil? ? nil : ((close / entry) - 1).round(4) }
    end

    def portfolio(assets)
      window = Calendar.window_for(@agent.horizon, round_started_on)
      {
        "as_of" => @as_of.iso8601, "horizon" => @agent.horizon,
        "round_started_on" => round_started_on.iso8601,
        "round_ends_on" => window[:ends_on]&.iso8601,
        "calendar_days_remaining" => window[:ends_on] && (window[:ends_on] - @as_of).to_i,
        "opening_new_round" => opening?,
        "cash_usd" => (opening? ? Round::STARTING_CASH : round.cash_balance).to_f.round(2),
        "top_n" => @agent.strategy.top_n, "hysteresis_band" => hysteresis_band, "max_picks" => max_picks,
        "fees_bps" => fees_by_category(assets)
      }
    end

    def fees_by_category(assets)
      assets.map(&:category).uniq.sort.index_with do |category|
        fees = @agent.fee_schedule_for(category)
        { "commission" => fees.commission_bps, "slippage" => fees.slippage_bps }
      end
    end

    def max_picks
      @agent.strategy.top_n + hysteresis_band
    end

    def hysteresis_band
      Calendar.hysteresis_band(@agent.horizon)
    end

    def opening?
      return @opening if defined?(@opening)

      @opening = @agent.opens_round_on?(@as_of)
    end

    def round
      @round ||= @agent.current_round
    end

    def round_started_on
      opening? ? @as_of : round.started_on
    end

    # A round that opens today starts flat: settlement liquidates the previous book first.
    def open_positions
      @open_positions ||= opening? ? [] : HoldingsService.call(round: round)
    end

    def held_assets
      open_positions.map(&:asset)
    end
  end
end
