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
      def beyond_luck = rare - (total * BY_LUCK)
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

    # :beyond luck, :within it, or :linked when it is beyond only by counting as separate the tests that share
    # a strategy or an asset: they hold on many of the same days, so they are lucky together.
    def verdict
      return :within unless clear_of_luck?(tests.map { |test| Group.new(subject: test, tests: [test]) })

      [by_strategy, by_asset].all? { |groups| clear_of_luck?(groups) } ? :beyond : :linked
    end

    # The asset with the most rare tests; nil without several on one.
    def busiest_asset
      symbol, count = rare.map(&:example_symbol).tally.max_by(&:last)
      { symbol: symbol, count: count } if count.to_i >= SAME_ASSET
    end

    # From the group whose typical test beats the most random dates.
    def by_strategy
      @by_strategy ||= groups(templates) { |template| tests.select { |test| test.example_key == template.key } }
    end

    def by_asset = @by_asset ||= groups(symbols) { |symbol| tests.select { |test| test.example_symbol == symbol } }

    # The strategy that comes first alone, by the share the page shows.
    def leader
      first, second = by_strategy
      first if second && second.typical_pct.floor < first.typical_pct.floor
    end

    private

    # By two standard errors, each group counting as one draw.
    def clear_of_luck?(groups)
      rare.size - by_luck > 2 * Math.sqrt(groups.sum { |group| group.beyond_luck**2 })
    end

    def groups(subjects)
      all = subjects.map { |subject| Group.new(subject: subject, tests: yield(subject)) }
      all.select { |group| group.tests.any? }.sort_by { |group| -group.typical_pct }
    end
  end
end
