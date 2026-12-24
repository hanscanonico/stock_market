# frozen_string_literal: true

module Arena
  # Whether the ready-made strategies picked better days than chance (docs/adr/0028-random-dates.md).
  class SkillOrLuckPage
    BY_LUCK = 0.05 # the share of tests that chance alone puts among RandomDates' rare ones
    ENOUGH_TESTS = 20 # for luck to give one
    SAME_ASSET = 3 # rare tests on one asset worth a remark

    # The tests of one strategy, or on one asset.
    Group = Data.define(:subject, :tests) do
      def total = tests.size
      def ahead = tests.count { |test| test.random_beaten_pct >= 50 }
      def rare = tests.count { |test| test.random_dates.verdict == :rare }
      def typical_pct = Median.of(tests.map(&:random_beaten_pct))
    end

    def self.build(singles = SingleAssetResults.build)
      page = new(singles)
      page if page.total >= ENOUGH_TESTS
    end

    def initialize(singles)
      @singles = singles
    end

    delegate :symbols, :templates, :result, :compared, :starts_on, :data_through, to: :@singles

    def tests = @tests ||= @singles.rows.select(&:random_dates)
    def total = tests.size
    def by_luck = total * BY_LUCK

    # From the hardest to get by chance.
    def rare
      @rare ||= tests.select { |test| test.random_dates.verdict == :rare }.sort_by { |test| -test.random_beaten_pct }
    end

    # Two standard errors above what luck gives, as if no two tests shared their price moves.
    def beyond_luck? = rare.size > by_luck + (2 * Math.sqrt(by_luck * (1 - BY_LUCK)))

    # The asset with the most rare tests; nil without several on one.
    def busiest_asset
      symbol, count = rare.map(&:example_symbol).tally.max_by(&:last)
      { symbol: symbol, count: count } if count.to_i >= SAME_ASSET
    end

    # From the group whose typical test beats the most random dates.
    def by_strategy
      @by_strategy ||= groups(templates) { |template| tests.select { |test| test.example_key == template.key } }
    end

    def by_asset = groups(symbols) { |symbol| tests.select { |test| test.example_symbol == symbol } }

    private

    def groups(subjects)
      all = subjects.map { |subject| Group.new(subject: subject, tests: yield(subject)) }
      all.select { |group| group.tests.any? }.sort_by { |group| -group.typical_pct }
    end
  end
end
