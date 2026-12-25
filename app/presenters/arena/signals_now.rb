# frozen_string_literal: true

module Arena
  # What the tests of the signals page would do at the prices that came since their last run (ADR 0026): the next
  # close once it is known, and until then the current price as that close.
  class SignalsNow
    delegate :symbols, :stale_symbols, :next_update, to: :@list

    # +closed_on+ is the day of a close, nil for the price of a day in progress.
    Answer = Data.define(:doing, :asset, :price, :closed_on)

    # Nil with current prices switched off.
    def self.build(positions) = (new(positions) if LiveQuotes::Board.enabled?)

    # Nil for a list of assets. +test+ is read with its last trade.
    def self.for_test(test)
      return unless test.example_symbol

      build([SignalsPage::Position.new(result: test, stance: Stance.after(test.last_trade))])
    end

    # +positions+ are SignalsPage::Position: the tests on an asset all ran up to the same day.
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

    # The strategies that need the day's high and low too, which come a little after its first prices.
    def waiting
      @positions.select { |position| days.key?(asset_of(position)) && checked.exclude?(position) }
                .map { |position| template(position) }.uniq
    end

    # What the first of the tests would do; nil without a new price.
    def answer
      position = checked.first
      return unless position

      asset = asset_of(position)
      doing = position.held ? %w[sell keep] : %w[buy wait]
      Answer.new(doing: trades.include?(position) ? doing.first : doing.last, asset: asset,
                 price: days[asset]&.close || asset.current_price, closed_on: closed_on(asset))
    end

    private

    def new_price_for?(position)
      asset = asset_of(position)
      next_closes.include?(asset) || (days.key?(asset) && rulebook(position).readable_from?(days[asset]))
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

    # { asset => the bar of its next close }: that of the day in progress, or of the day before if it isn't stored yet.
    def days = @days ||= in_progress.transform_values { |bar| bar.days.first }

    def in_progress
      @in_progress ||= @list.prices.select { |live| live.asset.current_price_date == @ran_through[live.asset.symbol] }
                            .to_h { |live| [live.asset, live.day_in_progress] }.compact
    end

    def closed_on(asset) = in_progress.key?(asset) ? in_progress[asset].day_before&.date : asset.current_price_date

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
