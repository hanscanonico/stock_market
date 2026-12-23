# frozen_string_literal: true

module Arena
  # What each ready-made strategy holds after the newest prices, and which ones have just bought or sold.
  class SignalsPage
    RECENT_DAYS = 7

    Position = Data.define(:result, :stance) do
      delegate :held, :since, to: :stance
      delegate :example, :example_symbol, to: :result
    end

    # Nil until several tests are up to date.
    def self.build(singles = SingleAssetResults.build)
      page = new(singles)
      page if page.positions.many?
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :symbols, :templates, :data_through, :counts, to: :@singles

    # Without the tests that a failed renewal left behind.
    def positions
      @positions ||= @singles.rows.filter_map do |result|
        stance = @singles.stance(result)
        Position.new(result: result, stance: stance) if stance
      end
    end

    def position(template, symbol) = by_key[[template.key, symbol]]
    def held(among = positions) = among.count(&:held)
    def positions_on(symbol) = positions.select { |position| position.example_symbol == symbol }

    # The positions taken or left in the last days, newest first.
    def changes
      @changes ||= positions.select { |position| position.since && position.since > data_through - RECENT_DAYS }
                            .sort_by.with_index { |position, index| [-position.since.jd, index] }
    end

    private

    def by_key = @by_key ||= positions.index_by { |position| position.result.values_at(:example_key, :example_symbol) }
  end
end
