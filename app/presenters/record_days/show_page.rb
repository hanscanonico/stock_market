# frozen_string_literal: true

module RecordDays
  class ShowPage
    attr_reader :asset

    delegate :symbol, :name, :kind, :market_name, :month, to: :asset
    delegate :first_date, :last_date, :worst, :best, :worst_day, :best_day, to: :result

    def self.build(symbol:)
      asset = RecordDays.find(symbol) or raise ActiveRecord::RecordNotFound
      new(asset: asset)
    end

    def initialize(asset:)
      @asset = asset
      raise ActiveRecord::RecordNotFound if result.nil? || worst.empty? || best.empty?
    end

    def sides = { worst: worst, best: best }
    def falls_with_market = worst.count { |day| day.market_change&.negative? }

    # Those of its own kind first.
    def others = RecordDays.all.partition { |other| other.kind == kind }.flatten - [asset]
    def drawdowns? = Drawdowns::ShowPage.find(symbol).present?

    # Those that have a page of their own.
    def new_york_session?(day) = asset.market == Markets::TradingDays::INDEX && day.market_change.present?

    # The place that the day in progress takes in the tables if it ends at its current price.
    def rank_now(live) = Assets::ExtremesService::Extremes.new(**sides).rank_of(live.change_in_progress)

    private

    def result
      @result ||= Assets::RecordDaysService.call(symbol: symbol, market: asset.market, month: month, from: asset.from)
    end
  end
end
