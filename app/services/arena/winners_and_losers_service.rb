# frozen_string_literal: true

module Arena
  # What the listed house Claude agents, and two rules in the same rounds, sold and kept on each day, from the ledger
  # and the stored closes (docs/adr/0064-winners-and-losers.md). Worked out again after each daily run.
  class WinnersAndLosersService
    include Callable
    include CachedRead

    KEY = "#{CachedRead::CACHE_VERSION}/arena/winners_and_losers".freeze
    # Past the next daily run, so a visitor never waits for the figures unless the cache lost them.
    KEPT = 4.days
    # A sale without costs is a takeover's payout or a feed that stopped (docs/adr/0016, 0017): no choice.
    Sale = Data.define(:fee, :proceeds, :shares) do
      def payout? = fee.zero?
    end

    # A rule that buys what breaks out upwards and one that buys the week's biggest falls.
    RULES = %w[bollinger_breakout dog_of_week].freeze
    DAYS = ShortlistOutcomesService::DAYS
    NEAR_DAYS = ShortlistOutcomesService::NEAR_DAYS

    def self.refresh = new.refresh

    def call = read_entry(KEY) || refresh

    def refresh
      WinnersAndLosers.from(cases, rules: RULES).tap { |found| Rails.cache.write(KEY, found, expires_in: KEPT) }
    end

    private

    def cases
      held = positions.group_by(&:arena_round_id)
      rounds.flat_map { |round| round_cases(round, held.fetch(round.id, [])) }
    end

    def round_cases(round, positions)
      days_of(round).flat_map do |day, group|
        book = positions.select { |position| position.entry_date < day && !position.exit_date&.before?(day) }
        sold = sales.fetch(round.id, {}).fetch(day, {})
        counted = book.size > 1 && !sold.values.all?(&:payout?)
        book.filter_map { |position| held_case(round, position, day, group, sold, counted) }
      end
    end

    def held_case(round, position, day, group, sales, counted)
      sale = sales[position.asset_id]
      return if sale&.payout?

      gain = gain(round.agent, position, day, sale)
      return if gain.nil? || gain.zero?

      sold = !sale.nil?
      after = after(position.asset, day) if counted && claude?(round) && gain.positive? != sold
      WinnersAndLosers::Case.new(group: group, asset_id: position.asset_id, day: day, gain: gain, sold: sold,
                                 counted: counted, after: after)
    end

    # [day, group]: a Claude agent's succeeded decisions in the round, by model; a rule's days with a sale.
    def days_of(round)
      if claude?(round)
        decisions.fetch(round.arena_agent_id, []).select { |as_of, _| round.days.cover?(as_of) }
      else
        sales.fetch(round.id, {}).keys.sort.map { |day| [day, round.agent.strategy_key] }
      end
    end

    # In % of the price paid with its costs, as Odean counted: a sale by what it brought in against the price the ledger
    # held then; a position kept by the day's low and high against the price restated to the bars (docs/adr/0064).
    def gain(agent, position, day, sale)
      fees = agent.fee_schedule_for(position.asset.category)
      return sold_gain(position, sale, fees) if sale

      on = PricedDay.for(day)
      close = bars.last(position.asset_id, on)
      bought_on = position.entry_priced_on || bars.last(position.asset_id, PricedDay.for(position.entry_date))&.first
      return if close.nil? || position.entry_usd_price.nil? || (bought_on && close.first <= bought_on)

      kept_gain(position, on, close.last, fees, paid(position.entry_usd_price, fees))
    end

    def sold_gain(position, sale, fees)
      price = paid_then.fetch(position.id)
      change(sale.proceeds / sale.shares, paid(price, fees)) if price
    end

    def paid(price, fees) = 1 / FeeSchedule.buy(cash: 1, close: price, fees: fees).shares

    def kept_gain(position, on, close, fees, paid)
      currency = position.asset.currency_or_usd
      rate = fx.rates([currency], on: on).fetch(currency) or return
      low, high = bars.range(position.asset_id, on).map do |price|
        change(FeeSchedule.sell(shares: 1, close: price * rate, fees: fees).proceeds, paid)
      end
      return unless low.positive? || high.negative?

      change(FeeSchedule.sell(shares: 1, close: close * rate, fees: fees).proceeds,
             paid)
    end

    def change(worth, paid) = ((worth / paid) - 1).to_f * 100

    # The name's change from the day's close to its last within four weeks, or to a takeover's cash, less the S&P
    # 500's between the same closes, as ShortlistOutcomesService measures it.
    def after(asset, day)
      (@after ||= {}).fetch([asset.id, day]) { @after[[asset.id, day]] = measure_after(asset, day) }
    end

    def measure_after(asset, day)
      from, close = bars.last(asset.id, PricedDay.for(day))
      return if from.nil? || newest_benchmark_close.nil? || from + DAYS > newest_benchmark_close

      to, value = ending(asset, from)
      return if to.nil?

      index = bars.last(benchmark_id, to)&.last.to_f / bars.last(benchmark_id, from)&.last
      ((value.to_f / close) - index) * 100
    end

    def ending(asset, from)
      deal = AssetTakeover::REGISTRY[asset.symbol]
      return [from + DAYS, deal.cash_per_share] if deal&.closed_by?(from + DAYS) && !deal.closed_by?(from)

      to, value = bars.last(asset.id, from + DAYS)
      [to, value] if to && to >= from + DAYS - NEAR_DAYS
    end

    def claude?(round) = (@claude_keys ||= StrategyRegistry.claude_keys).include?(round.agent.strategy_key)

    def agents = Agent.listed.where(user_id: nil, strategy_key: [*StrategyRegistry.claude_keys, *RULES])

    # Every Claude round, and the rules' rounds that a Claude agent played too.
    def rounds
      @rounds ||= begin
        all = Round.where(arena_agent_id: agents.select(:id)).includes(:agent).to_a
        played = all.select { |round| claude?(round) }.to_set { |round| [round.horizon, round.started_on] }
        all.select { |round| claude?(round) || played.include?([round.horizon, round.started_on]) }
      end
    end

    # As every reader of a holding sees it, restated from the close it was bought at (docs/adr/0024).
    def positions
      @positions ||= begin
        stored = Position.where(arena_round_id: rounds.map(&:id)).includes(:asset).to_a
        @paid_then = stored.to_h { |position| [position.id, position.entry_usd_price] }
        HoldingsService.restate(stored)
      end
    end

    # { position id => its price in dollars as the ledger holds it, the scale of the sales it made }
    def paid_then
      positions
      @paid_then
    end

    # { round id => { day => { asset id => its sales that day, in dollars } } }
    def sales
      @sales ||= Trade.where(arena_round_id: rounds.map(&:id), side: "sell")
                      .group(:arena_round_id, :executed_on, :asset_id)
                      .pluck(:arena_round_id, :executed_on, :asset_id, "SUM(fee)", "SUM(cash_delta)", "SUM(shares)")
                      .each_with_object({}) do |(id, day, asset_id, *sums), found|
                        ((found[id] ||= {})[day] ||= {})[asset_id] = Sale.new(*sums)
                      end
    end

    # { agent id => [[as_of, model]] }, oldest first. The payloads stay unread.
    def decisions
      @decisions ||= Decision.status_succeeded.where(arena_agent_id: claude_rounds.map(&:arena_agent_id)).order(:as_of)
                             .pluck(:arena_agent_id, :as_of, :model)
                             .group_by(&:first).transform_values { |rows| rows.map { |row| row.drop(1) } }
    end

    def claude_rounds = rounds.select { |round| claude?(round) }

    def bars
      @bars ||= StoredCloses.new(asset_ids: [*positions.map(&:asset_id).uniq, benchmark_id],
                                 from: positions.map(&:entry_date).min.to_date - 14, to: newest_benchmark_close)
    end

    def fx
      @fx ||= Replay::FxRates.new(positions.map { |position| position.asset.currency_or_usd }.uniq,
                                  ends_on: newest_benchmark_close)
    end

    def benchmark_id
      @benchmark_id ||= Asset.where(symbol: Benchmark::SYMBOL).pick(:id)
    end

    def newest_benchmark_close
      @newest_benchmark_close ||= Assets::Value.where(asset_id: benchmark_id).maximum(:date)
    end
  end
end
