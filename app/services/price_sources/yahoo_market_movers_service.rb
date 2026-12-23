# frozen_string_literal: true

module PriceSources
  # The US market's biggest moves and most traded shares of the session, in the source's ready rankings: companies
  # worth over $2 billion. The moves are over 3% up or 2.5% down, by shares at $5 or more.
  class YahooMarketMoversService
    include Callable
    include LiveRequest

    RANKING_URL = "https://query2.finance.yahoo.com/v1/finance/screener/predefined/saved"
    RANKINGS = { gainers: "day_gainers", losers: "day_losers", most_traded: "most_actives" }.freeze
    # The source ranks on figures a little older than those it gives.
    ORDERS = { gainers: ->(mover) { -mover.change_percent }, losers: :change_percent.to_proc,
               most_traded: ->(mover) { -mover.volume } }.freeze
    SHOWN = 10

    def initialize(http: ImpersonatedHttpService.new)
      @http = http
    end

    def call
      rows = RANKINGS.transform_values { |ranking| rows(ranking) }
      lists = rows.to_h { |key, list| [key, list.filter_map { |row| mover(row) }.sort_by(&ORDERS.fetch(key))] }
      LiveQuotes::MarketMovers.new(lists: lists, fetched_at: Time.current,
                                   trading: rows.values.flatten.any? { |row| row[:marketState] == "REGULAR" })
    end

    private

    def rows(ranking)
      answer = live_answer(RANKING_URL, { scrIds: ranking, count: SHOWN })
      answer => { finance: { result: [{ quotes: Array => rows }] } }
      rows
    rescue NoMatchingPatternError
      unreadable
    end

    def mover(row)
      figures = { price: row[:regularMarketPrice], change_percent: row[:regularMarketChangePercent],
                  volume: row[:regularMarketVolume], at: row[:regularMarketTime] }
      name = row[:longName].presence || row[:shortName].presence
      return unless row[:symbol].present? && name && figures.values.all?(Numeric)

      at = Time.zone.at(figures[:at].clamp(..Time.current.to_i))
      LiveQuotes::MarketMovers::Mover.new(symbol: row[:symbol], name: name.strip, **figures, at: at)
    end
  end
end
