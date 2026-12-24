# frozen_string_literal: true

module Arena
  # What each ready-made strategy holds after the newest prices, and which ones have just bought or sold.
  class SignalsPage
    RECENT_DAYS = 7

    Position = Data.define(:result, :stance) do
      delegate :held, :since, to: :stance
      delegate :example, :example_symbol, to: :result

      def state = held ? "invested" : "cash"
      def trade = held ? "bought" : "sold"
    end

    # Nil until several tests are up to date, and once their prices are too old to call today's.
    def self.build(singles = SingleAssetResults.build)
      page = new(singles)
      page if page.positions.many? && page.data_through > RECENT_DAYS.days.ago.to_date
    end

    def initialize(singles)
      @singles = singles
    end

    # Without the tests that a failed renewal left behind.
    def positions
      @positions ||= @singles.rows.filter_map do |result|
        stance = @singles.stance(result)
        Position.new(result: result, stance: stance) if stance
      end
    end

    def symbols = @singles.symbols & positions.map(&:example_symbol)
    def templates = @singles.templates.select { |template| symbols.any? { |symbol| position(template, symbol) } }
    def position(template, symbol) = by_key[[template.key, symbol]]
    def data_through = positions.map { |position| position.result.data_through }.max

    def total = positions.size
    def held = positions.count(&:held)
    def held_on(symbol) = on(symbol).count(&:held)
    def total_on(symbol) = on(symbol).size

    # The positions taken or left in the last days, newest first.
    def changes
      @changes ||= positions.select { |position| position.since && position.since > data_through - RECENT_DAYS }
                            .sort_by.with_index { |position, index| [-position.since.jd, index] }
    end

    def bought = changes.count(&:held)
    def sold = changes.size - bought

    # Nil with current prices switched off.
    def now = @now ||= (SignalsNow.new(positions) if LiveQuotes::Board.enabled?)

    # Over their whole test, not these days.
    def won = positions.count { |position| position.result.beat_holding? }
    def calmer = positions.count { |position| position.result.fell_less? }

    private

    def on(symbol) = positions.select { |position| position.example_symbol == symbol }
    def by_key = @by_key ||= positions.index_by { |position| position.result.values_at(:example_key, :example_symbol) }
  end
end
