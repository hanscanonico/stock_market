# frozen_string_literal: true

module Arena
  # What the tests of the signals page would do at the prices that came since their last run (ADR 0026): the next
  # close once it is stored, and until then the current price as that close.
  class SignalsNow
    delegate :symbols, :stale_symbols, :next_update, to: :@list

    # +positions+ are those of a SignalsPage: the tests on an asset all ran up to the same day.
    def initialize(positions)
      @positions = positions
      @ran_through = positions.to_h { |position| [position.example_symbol, position.result.data_through] }
      @list = LiveQuotes::PriceList.new(Asset.where(symbol: @ran_through.keys), extended_hours: false)
    end

    # Whether the page should keep what it shows until these prices come.
    def awaited? = @list.known_prices.size < symbols.size

    def checked = @checked ||= @positions.select { |position| new_price_for?(position) }
    def trades = @trades ||= checked.select { |position| trades?(position) }

    # { symbol => positions }
    def buying = trades.reject(&:held).group_by(&:example_symbol)
    def selling = trades.select(&:held).group_by(&:example_symbol)

    # The strategies that need the whole day, not just its price.
    def waiting
      @positions.reject { |position| rulebook(position).price_alone? || checked.include?(position) }
                .map { |position| template(position) }.uniq
    end

    private

    def new_price_for?(position)
      asset = asset_of(position)
      next_closes.include?(asset) || (days.key?(asset) && rulebook(position).price_alone?)
    end

    # The assets whose next close is stored. After two, a test may have traded at the first.
    def next_closes
      @next_closes ||= begin
        oldest_run = @ran_through.values.min
        closes = Assets::Value.where(asset: assets.values, date: oldest_run.tomorrow..).pluck(:asset_id, :date)
        assets.values.select do |asset|
          closes.one? { |asset_id, date| asset_id == asset.id && date > @ran_through[asset.symbol] }
        end
      end
    end

    # { asset => the bar of its day in progress }
    def days
      @days ||= @list.prices.select { |live| live.asset.current_price_date == @ran_through[live.asset.symbol] }
                     .to_h { |live| [live.asset, live.day_in_progress] }.compact
    end

    def trades?(position)
      state = ->(rule) { answers[[rule, asset_of(position)]].state }
      position.held ? rulebook(position).sells?(&state) : rulebook(position).buys?(&state)
    end

    def answers
      @answers ||= begin
        pairs = checked.flat_map { |position| rulebook(position).rules.map { |rule| [rule, asset_of(position)] } }
        Indicators::ConditionEvaluationService.answers(pairs, newest: days.transform_keys(&:id))
      end
    end

    def assets = @assets ||= @list.prices.map(&:asset).index_by(&:symbol)
    def asset_of(position) = assets[position.example_symbol]
    def template(position) = RuleTemplate.find(position.result.example_key)

    def rulebook(position)
      @rulebooks ||= Hash.new { |books, template| books[template] = Rulebook.build(template.config) }
      @rulebooks[template(position)]
    end
  end
end
