# frozen_string_literal: true

module Arena
  # Famous strategies before and since the text that made their rule known, each beside the S&P 500 over the same
  # days: docs/adr/0066-since-the-book.md.
  class SinceTheBookPage
    extend CachedRead

    Row = Data.define(:book, :split) do
      delegate :before, :since, to: :split
    end

    attr_reader :rows, :data_through

    # Nil until every book has its test, so that the counts cover them all.
    def self.build
      stored = cache_read("arena/since_the_book", Backtest.books.renewal_fingerprint) { splits }
      new(stored) if stored.keys.sort == Book.all.map(&:id).sort
    end

    # Each book's split, with the last close its test saw: { id => [BookSplit, date] }.
    def self.splits
      Backtest.books.select(:example_key, :equity, :benchmark, :data_through).to_h do |test|
        book = Book.find(test.example_key)
        [book.id, [BookSplit.new(equity: test.equity, benchmark: test.benchmark, splits_on: book.splits_on),
                   test.data_through]]
      end
    end
    private_class_method :splits

    # The row of the strategy whose page is +test+, a Classic or an Example.
    def self.row_for(test)
      book = Book.of(test)
      book && build&.rows&.find { |row| row.book == book }
    end

    def initialize(stored)
      @rows = Book.all.map { |book| Row.new(book: book, split: stored.fetch(book.id).first) }
      @data_through = stored.values.filter_map(&:last).max
    end

    def measured_before = rows.select(&:before)
    def before_count(verdict) = measured_before.count { |row| row.before.verdict == verdict }
    def since_count(verdict) = rows.count { |row| row.since.verdict == verdict }

    # Those beside which the page sets a plain mix, by what it found.
    def beside_mix(verdict) = rows.select { |row| row.since.mix_verdict == verdict }
    def without_mix = rows.reject { |row| row.since.mix_verdict }
    def fell_less = rows.count { |row| row.since.max_drawdown_pct.round > row.since.held_max_drawdown_pct.round }
  end
end
