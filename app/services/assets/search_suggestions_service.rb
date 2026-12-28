# frozen_string_literal: true

module Assets
  # The assets someone may have meant by a search that found nothing.
  class SearchSuggestionsService
    include Callable

    LIMIT = 3
    LENGTHS = (4..40) # shorter text is close to everything, and distances get slow on longer text
    FILLER_WORDS = %w[and et vs the of de du company corporation corp inc
                      stock stocks share shares price action actions cours bourse prix].freeze

    Candidate = Data.define(:symbol, :words) do
      # The symbol counts as one or two: "LVMH MC.PA".
      def every_word?(others)
        of_symbol = symbol.downcase.scan(/[a-z0-9]+/)
        others.all? { |other| of_symbol.include?(other) || words.any? { |word| word.start_with?(other) } }
      end

      # Words are also joined with their neighbours: "cocacola", "dowjones".
      def slips(text, word_count)
        runs = (1..(word_count + 1)).flat_map { |size| words.each_cons(size).map(&:join) }
        [symbol.downcase.delete("^a-z0-9"), *runs].map { |run| slips_between(text, run) }.min
      end

      private

      # Two swapped letters are one slip, which Levenshtein counts as two.
      def slips_between(text, run)
        distance = DidYouMean::Levenshtein.distance(text, run)
        distance == 2 && text.chars.tally == run.chars.tally ? 1 : distance
      end
    end

    def initialize(query:)
      @query = query
      @words = words_of(query.to_s)
      @text = @words.join
    end

    def call
      return [] if @query.blank?

      in_another_category.presence || Asset.in_symbol_order(similar.first(LIMIT).map(&:symbol)).presence || in_capitals
    end

    private

    def in_another_category = Asset.search(@query).order(:symbol).first(LIMIT)

    # "NVDA earnings", but not "LOW VOLATILITY ETF".
    def in_capitals
      return [] unless @query.match?(/[[:lower:]]/)

      Asset.in_symbol_order(@query.scan(/\^?\b[A-Z][A-Z0-9.=-]+[A-Z0-9]\b/).uniq).first(LIMIT)
    end

    def similar = LENGTHS.cover?(@text.length) ? with_every_word.presence || closest : []

    def with_every_word
      @words.one? ? [] : candidates.select { |candidate| candidate.every_word?(@words) }
    end

    def closest
      allowed = @text.length > 5 ? 2 : 1
      by_slips = candidates.group_by { |candidate| candidate.slips(@text, @words.size) }
      by_slips.slice(*0..allowed).min_by(&:first)&.last.to_a
    end

    # The plainest name first: "S&P 500" before the funds that track it.
    def candidates
      @candidates ||= begin
        nicknames = Asset.nicknames
        names = Asset.order(:symbol).to_h { |a| [a.symbol, [a.processed_name, nicknames[a.symbol]].compact.join(" ")] }
        names.sort_by { |_symbol, name| name.length }
             .map { |symbol, name| Candidate.new(symbol: symbol, words: words_of(name)) }
      end
    end

    def words_of(text) = Asset.fold_name(text).gsub(/[^a-z0-9]+/, " ").split - FILLER_WORDS
  end
end
