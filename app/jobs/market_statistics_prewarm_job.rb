# frozen_string_literal: true

class MarketStatisticsPrewarmJob < ApplicationJob
  queue_as :maintenance

  # But for the sectors, at their live prices, the pictures take seconds to work out after a sync, then are cached.
  # So are the home page's answers, the ready pairs, the year's numbers and the stock picks races, lest a visitor wait.
  def perform
    # Each language draws the index of its own market.
    I18n.available_locales.each { |locale| I18n.with_locale(locale) { prepare } }
    MarketEvents::IndexPage.build.prepare
    ThenAndNow::ReadyPair::ALL.each { |ready| ThenAndNow::ShowPage.new(ready: ready).prepare }
    Ipos::AgesService.call
    WarsAndAttacks::CasesService.call
    FedRateCycles::TurnsService.call
    MarketHolidays::AroundService.call
    Sp500Joins::ResultsService.call
    AiStockPicks::ResultsService.call
    prepare_year_numbers
    StockPicksRaces.years.each { |year| StockPicksRaces::ShowPage.build(year: year).lines }
  end

  private

  # The pages each number comes from are the same for every year. In January the year under way has none.
  def prepare_year_numbers
    Markets::PeriodService.years.last(2).rfind { |year| Markets::YearPage.build(year: year).numbers&.numbers }
  rescue ActiveRecord::RecordNotFound
    nil
  end

  def prepare
    MarketStatistics::IndexPage.build.sections
    Assets::HomePage.build.prepare
  end
end
