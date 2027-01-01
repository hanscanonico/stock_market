# frozen_string_literal: true

module AiStockPicks
  # /chatgpt-stock-picks: what the stock lists AIs gave journalists did next, beside the S&P 500 and the Nasdaq 100,
  # and beside random lists of the same size (ADR 0071).
  class IndexPage
    HORIZONS = [*ResultsService::PERIODS, :now].freeze
    # The first year answers whether the lists beat the index; the lists bought since are still young.
    ANSWER = 12
    NAMES_SHOWN = 10
    # Two averages this many whole points apart or fewer, as shown, are called level.
    CLOSE = 2

    # Means of growths, what 1 became; counts of lists ahead.
    Summary = Data.define(:key, :count, :stock, :index, :nasdaq, :ahead, :ahead_of_nasdaq)
    # A company and how many lists named it.
    Name = Data.define(:symbol, :count)

    def self.build = new

    def result = @result ||= ResultsService.call
    def last_date = result&.newest
    delegate :outcomes, to: :result
    def shown? = result.present? && summary_of(:now).present?

    def newest_first = outcomes.sort_by { [-it.list.published_on.jd, it.list.key] }
    def list_count = outcomes.size

    def summaries
      @summaries ||= HORIZONS.filter_map do |key|
        moves = outcomes.filter_map { it.moves[key] }
        summary(key, moves) if moves.any?
      end
    end

    def summary_of(key) = summaries.find { it.key == key }

    # The lists bought in the twelve months to the newest session, which have no first year yet.
    def recent = @recent ||= outcomes.select { it.now && !it.moves.key?(ANSWER) }
    def recent_summary = (summary(:recent, recent.map(&:now)) if recent.any?)

    # Whether a smaller share of the recent lists is ahead of the index than of the older ones after a year.
    def slowed?
      year = summary_of(ANSWER)
      recent_summary && year && (recent_summary.ahead * year.count < year.ahead * recent_summary.count)
    end

    def names
      @names ||= outcomes.flat_map { |found| found.list.symbols.map { AiStockPicks.company(it) }.uniq }.tally
                         .map { Name.new(*it) }.sort_by { [-it.count, it.symbol] }
    end

    def top_names = names.first(NAMES_SHOWN)
    def most_named = names.first

    # The lists that beat more than half of their random lists, and how many have draws.
    def beat_most = ranked.count { it.beaten_share > 50 }
    def ranked = @ranked ||= outcomes.select(&:beaten_share)

    def missing = @missing ||= outcomes.flat_map { it.missing.map(&:symbol) }.uniq.sort_by { name_of(it) }
    def symbol_count = AiStockPicks.symbols.size
    def priced_count = symbol_count - missing.size

    def name_of(symbol)
      assets[symbol]&.processed_name || SymbolsNames::StockNames::NAMES.dig(symbol, :name) || Sp500.name_of(symbol) ||
        symbol
    end

    def self.standing(stock, other)
      gap = ((stock - 1) * 100).round - ((other - 1) * 100).round
      return :level if gap.abs <= CLOSE

      gap.positive? ? :ahead : :behind
    end

    def name_in_text(symbol) = Asset.name_in_text(symbol) || name_of(symbol)
    def listed?(symbol) = assets.key?(symbol)
    def takeover(symbol) = AssetTakeover::REGISTRY[symbol]

    private

    def summary(key, moves)
      count = moves.size
      Summary.new(key: key, count: count, stock: moves.sum(&:stock) / count, index: moves.sum(&:index) / count,
                  nasdaq: moves.sum(&:nasdaq) / count, ahead: moves.count(&:ahead?),
                  ahead_of_nasdaq: moves.count(&:ahead_of_nasdaq?))
    end

    def assets = @assets ||= Asset.where(symbol: AiStockPicks.symbols).index_by(&:symbol)
  end
end
