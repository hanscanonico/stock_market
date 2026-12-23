# frozen_string_literal: true

module Arena
  class WinRatePage
    # Nil until enough tests won most of their trades, and enough others didn't.
    def self.build(singles = SingleAssetResults.build)
      new(singles) if singles.win_rates.any? && singles.win_rates.tallies
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :symbols, :templates, :result, :compared, :starts_on, :data_through, to: :@singles

    def rates = @singles.win_rates
    def holding = @singles.holding(WinRates::SYMBOL)
  end
end
