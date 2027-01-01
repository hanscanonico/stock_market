# frozen_string_literal: true

module Arena
  # What some agents sold and kept on the days they sold something, counted as Odean (1998) counted people, and what
  # the winners they kept and the losers they sold did next (docs/adr/0064-winners-and-losers.md).
  class WinnersAndLosers < Data.define(:versions, :rules, :bands, :paid)
    ENOUGH_POSITIONS = 50
    # Gains and losses since the purchase, in %, that open each band; the last one has no end.
    BAND_STARTS = [-Float::INFINITY, -10, -5, -2, 0, 2, 5, 10].freeze
    SURE_AFTER_MONTHS = 6
    # The four weeks each day's outcome spans: days that close together share weeks, so they are redrawn in blocks.
    BLOCK_DAYS = 28

    # A position held as a day's decision began: +gain+ as Odean counted and +by_close+ at the day's close, in %, nil
    # for neither; +counted+ on a day with a sale in a book of two or more; +after+, see ADR 0064.
    Case = Data.define(:group, :asset_id, :day, :gain, :by_close, :sold, :counted, :after) do
      # A version keeping or selling one name on one day counts once that day, however many rounds held it.
      def choice(side = gain) = [group, asset_id, day, sold, side.positive?]
      def in_rows? = counted && !gain.nil?
      # A winner kept or a loser sold: what "Did it pay?" follows.
      def against_habit? = in_rows? && gain.positive? != sold
    end

    Row = Data.define(:group, :winners, :winners_sold, :losers, :losers_sold) do
      def positions = winners + losers
      def enough? = positions >= ENOUGH_POSITIONS && winners.positive? && losers.positive?
      def winners_pct = share(winners_sold, winners)
      def losers_pct = share(losers_sold, losers)

      private

      def share(part, whole) = (part * 100.0 / whole if whole.positive?)
    end

    # +from+ and +to+ in %; a loss band holds its end, a gain band its start.
    Band = Data.define(:from, :to, :positions, :sold) do
      def sold_pct = sold * 100.0 / positions

      # [the words' key, then the edges they name, in %]
      def label
        return [:loss_from, -to] if from.infinite?
        return [:loss_up_to, -from] if to&.zero?
        return [:loss, -to, -from] if from.negative?
        return [:gain_up_to, to] if from.zero?

        to ? [:gain, from, to] : [:gain_from, from]
      end
    end

    # +mean+: how many points more the winners kept did than the losers sold, against the S&P 500; +low+ and +high+
    # hold 9 redrawings of the four-week blocks in 10. +kind+: :early (ADR 0064), :likely or :unclear.
    Paid = Data.define(:kind, :mean, :low, :high, :days, :blocks, :kept, :sold, :first_on, :last_on)

    SOURCE = "https://faculty.haas.berkeley.edu/odean/papers%20current%20versions/areinvestorsreluctant.pdf"
    # 10,000 accounts at a US discount broker, 1987 to 1993: Odean (1998), Table I.
    PEOPLE = Row.new(group: "people", winners: 13_883 + 79_658, winners_sold: 13_883, losers: 11_930 + 110_348,
                     losers_sold: 11_930)

    # +rules+: the strategy keys whose cases are rules' rather than a model version's, in the order shown.
    def self.from(cases, rules:)
      versions, theirs = rows(cases.select(&:in_rows?).uniq(&:choice)).partition { |row| rules.exclude?(row.group) }
      versions = versions.sort_by { |row| ClaudeModelOrder.of(row.group) }
      mine = of_ready(cases, versions)
      new(versions: versions, rules: theirs.sort_by { |row| rules.index(row.group) }, bands: bands(mine),
          paid: paid(mine.select(&:after).uniq(&:choice)))
    end

    def self.of_ready(cases, versions)
      ready = versions.select(&:enough?).map(&:group)
      cases.select { |found| ready.include?(found.group) }
    end

    def self.rows(cases)
      cases.group_by(&:group).map do |group, found|
        winners, losers = found.partition { |one| one.gain.positive? }
        Row.new(group: group, winners: winners.size, winners_sold: winners.count(&:sold), losers: losers.size,
                losers_sold: losers.count(&:sold))
      end
    end

    # By the day's close, sales and positions kept alike.
    def self.bands(cases)
      cases = cases.select(&:by_close).uniq { |one| one.choice(one.by_close) }
      BAND_STARTS.zip(BAND_STARTS.drop(1)).filter_map do |from, to|
        found = cases.select { |one| in_band?(one.by_close, from, to) }
        Band.new(from: from, to: to, positions: found.size, sold: found.count(&:sold)) if found.any?
      end
    end

    def self.in_band?(gain, from, to)
      return from < gain && (to.nil? || gain <= to) if from.negative?

      from <= gain && (to.nil? || gain < to)
    end

    def self.paid(cases)
      first_on = cases.map(&:day).min
      blocks = cases.group_by { |found| (found.day - first_on).to_i / BLOCK_DAYS }.sort.map { |_, found| totals(found) }
      mean = gap(blocks.transpose.map(&:sum)) if blocks.any?
      drawn(cases, blocks, mean) unless mean.nil?
    end

    def self.drawn(cases, blocks, mean)
      drawn = DrawnDays.new(blocks) { |totals| gap(totals) }
      first_on, last_on = cases.map(&:day).minmax
      low, high = drawn.range
      Paid.new(kind: kind(drawn, blocks.size, first_on, last_on), mean: mean, low: low, high: high,
               days: cases.map(&:day).uniq.size, blocks: blocks.size, kept: cases.count { |found| !found.sold },
               sold: cases.count(&:sold), first_on: first_on, last_on: last_on)
    end

    def self.totals(cases)
      sold, kept = cases.partition(&:sold)
      [kept.sum(&:after), kept.size, sold.sum(&:after), sold.size]
    end

    def self.gap((kept, kept_count, sold, sold_count))
      kept.fdiv(kept_count) - sold.fdiv(sold_count) if kept_count.positive? && sold_count.positive?
    end

    # Under DrawnDays::ENOUGH blocks, leaving one out leaves too few to test anything.
    def self.kind(drawn, blocks, first_on, last_on)
      return :early if first_on >> SURE_AFTER_MONTHS > last_on || blocks < DrawnDays::ENOUGH

      drawn.side == :unclear ? :unclear : :likely
    end

    private_class_method :of_ready, :rows, :bands, :in_band?, :paid, :drawn, :totals, :gap, :kind

    delegate :any?, to: :versions

    def ready = versions.select(&:enough?)

    # The versions with enough positions together; a newer one may choose differently.
    def together
      return if ready.size < 2

      Row.new(group: nil, **%i[winners winners_sold losers losers_sold].index_with { |part| ready.sum(&part) })
    end

    # Together if more than one version is ready, else the one.
    def headline = together || ready.first
  end
end
