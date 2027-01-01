# frozen_string_literal: true

module Arena
  # Famous strategies before and since the text that made their rule known, each beside the S&P 500 over the same
  # days: docs/adr/0066-since-the-book.md.
  class SinceTheBookPage
    extend CachedRead

    Row = Data.define(:book, :split) do
      delegate :before, :since, to: :split

      def chart = Charts::Lead.new(split.lead.rows, marked_on: split.lead.split_on)
    end

    # A test's split changes only when it is renewed, which its key follows.
    SPLIT_TTL = 1.week

    attr_reader :rows, :data_through

    # Nil until every book has its test, so that the counts cover them all.
    def self.build
      stored = Backtest.books.without_series.to_h do |test|
        [Book.find(test.example_key).id, [split_of(test), test.data_through]]
      end
      new(stored) if stored.keys.sort == Book.all.map(&:id).sort
    end

    # Each test's long series are read once per renewal, by the job that renewed it.
    def self.split_of(test)
      cache_read("arena/since_the_book", "#{test.id}-#{test.finished_at.to_i}", expires_in: SPLIT_TTL) do
        series = Backtest.where(id: test.id).pick(:equity, :benchmark)
        BookSplit.new(equity: series.first, benchmark: series.last, splits_on: Book.find(test.example_key).splits_on)
      end
    end
    private_class_method :split_of

    # The row of the strategy whose page is +test+, once it has a part since its text.
    def self.row_for(test)
      book = Book.of(test)
      book && build&.measured_since&.find { |row| row.book == book }
    end

    def initialize(stored)
      @rows = Book.all.map { |book| Row.new(book: book, split: stored.fetch(book.id).first) }
      @data_through = stored.values.filter_map(&:last).max
    end

    def measured_before = rows.select(&:before)
    def measured_since = rows.select(&:since)
    def before_count(verdict) = measured_before.count { |row| row.before.verdict == verdict }
    def since_count(verdict) = measured_since.count { |row| row.since.verdict == verdict }

    # Those beside which the page sets a plain mix, by what it found.
    def beside_mix(verdict) = measured_since.select { |row| row.since.mix_verdict == verdict }

    def fell_less
      measured_since.count { |row| row.since.max_drawdown_pct.round > row.since.held_max_drawdown_pct.round }
    end
  end
end
