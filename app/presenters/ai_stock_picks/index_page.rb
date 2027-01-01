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

    # The counted lists by year of their article, newest first, then those not counted.
    def list_groups
      years = newest_first.select(&:counted?).group_by { it.list.published_on.year }.to_a
      uncounted = newest_first.reject(&:counted?)
      uncounted.any? ? years + [[:uncounted, uncounted]] : years
    end

    def list_count = outcomes.size
    def counted = @counted ||= outcomes.select(&:counted?)

    def summaries
      @summaries ||= HORIZONS.filter_map do |key|
        moves = counted.filter_map { it.moves[key] }
        summary(key, moves) if moves.any?
      end
    end

    # One line per publisher, most lists first: a publisher with many lists weighs on every average.
    def publishers
      @publishers ||= counted.group_by { it.list.publisher }
                             .map { |publisher, found| summary(publisher, found.map(&:now)) }
                             .sort_by { [-it.count, it.key] }
    end

    def models = LISTS.map(&:chosen_by).tally.sort_by { |model, count| [-count, model] }.map(&:first)

    def summary_of(key) = summaries.find { it.key == key }

    # The lists counted that have no first year yet.
    def recent = @recent ||= counted.reject { it.moves.key?(ANSWER) }
    def recent_summary = (summary(:recent, recent.map(&:now)) if recent.any?)

    TRENDS = { -1 => :fewer, 0 => :as_many, 1 => :more }.freeze

    # Whether a smaller, equal or larger share of the recent lists is ahead of the index than of those a year old.
    def trend
      year = summary_of(ANSWER)
      return unless recent_summary && year

      TRENDS.fetch((recent_summary.ahead * year.count) <=> (year.ahead * recent_summary.count))
    end

    def names
      @names ||= outcomes.flat_map { |found| found.list.symbols.map { AiStockPicks.company(it) }.uniq }.tally
                         .map { Name.new(*it) }.sort_by { [-it.count, it.symbol] }
    end

    def top_names = names.first(NAMES_SHOWN)
    def most_named = names.first

    # The lists that beat more than half of their random lists, and how many have draws.
    def beat_most = ranked.count { it.beaten_share > 50 }
    def ranked = @ranked ||= counted.select(&:beaten_share)
    # How often the middle random list, in equal parts, made less than the S&P 500 over the same sessions.
    def random_behind = ranked.count { it.random_middle < (it.now.index - 1) * 100 }

    def missing = @missing ||= outcomes.flat_map { it.missing.map(&:symbol) }.uniq.sort_by { name_of(it) }
    def symbol_count = AiStockPicks.symbols.size
    def priced_count = symbol_count - missing.size

    def name_of(symbol)
      assets[symbol]&.processed_name || SymbolsNames::StockNames::NAMES.dig(symbol, :name) || Sp500.name_of(symbol) ||
        AiStockPicks::NAMES.fetch(symbol, symbol)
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
