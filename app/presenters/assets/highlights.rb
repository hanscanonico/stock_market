# frozen_string_literal: true

module Assets
  # What a visitor who came for the price of an asset can also learn from the site about it.
  class Highlights
    STAKE = 10_000
    YEARS = { "10y" => 10, "5y" => 5, "3y" => 3, "1y" => 1 }.freeze
    INVESTED_IN = %w[stock etf index crypto commodity].freeze

    Growth = Data.define(:years, :from, :worth)

    attr_reader :asset, :tests

    def self.bought?(asset) = INVESTED_IN.include?(asset.category) && asset.symbol != Asset::VOLATILITY_INDEX

    # +returns+ are the cells of its strip, and +tests+ those of the strategies on it, if any.
    def initialize(asset:, returns:, tests:)
      @asset = asset
      @returns = returns
      @tests = tests
    end

    def any? = [tests, growth].any?

    # Over the longest of the periods with a price at its start.
    def growth
      return unless self.class.bought?(asset)

      cells = Array(@returns).select { |cell| cell[:available] }.index_by { |cell| cell[:key] }
      key = YEARS.keys.find { |period| cells.key?(period) } or return
      Growth.new(years: YEARS[key], from: cells[key][:from], worth: rounded(STAKE * (1 + (cells[key][:value] / 100))))
    end

    private

    # To three digits: the simulation it leads to stops at the last close.
    def rounded(amount) = amount < 100 ? amount.round : amount.round(2 - Math.log10(amount).floor)
  end
end
