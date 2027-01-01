# frozen_string_literal: true

module Sp500Joins
  # /joining-the-sp-500: what the companies the S&P 500 chose did before and after they joined, beside the index and
  # beside the members already in over the same sessions (ADR 0065).
  class IndexPage
    # :before is the year up to the last close before the change; the others are months after it.
    HORIZONS = [:before, *ResultsService::PERIODS].freeze
    ANSWER = 12
    NEWS_SINCE = 2020
    DRAWS = 1_000
    # The gap between the two lines is drawn again from the days the additions came on, not from the additions.
    KEPT = (0.05..0.95)

    # A share is 0 to 1; +middle+ and +index+ are growths, what 1 became.
    Line = Data.define(:count, :rose, :middle, :ahead)
    Horizon = Data.define(:key, :moves, :line, :index, :earlier, :days) do
      def mean = moves.sum(&:stock) / moves.size
      # A few stocks that did very well pull the mean above the middle one.
      def skewed? = mean > line.middle
    end
    # Growths, what 1 became at the session after S&P's notice.
    News = Data.define(:count, :mean, :middle, :index)

    def self.build = new

    def result = @result ||= ResultsService.call
    def last_date = result&.newest
    delegate :additions, to: :result
    def counted = @counted ||= additions.reject(&:missing)

    # { reason => count } of the chosen companies with no close before they joined.
    def missing = additions.filter_map(&:missing).tally.sort_by { -it.last }.to_h

    def horizons
      @horizons ||= HORIZONS.filter_map do |key|
        moves = counted.filter_map { key == :before ? it.before : it.after[key] }
        horizon(key, moves) if moves.any?
      end
    end

    def horizon_of(key) = horizons.find { it.key == key }

    # [low, high] in points: how far apart the new members' share ahead of the index and that of the members +against+
    # (:earlier, all those already in, or :alike, those that had risen about as much) could be, given the days.
    def gap_range(key = ANSWER, against: :earlier)
      days = clusters(key, against)
      return if days.size < 2

      random = Random.new(key)
      gaps = Array.new(DRAWS) { gap(Array.new(days.size) { days.sample(random: random) }) }.sort
      [gaps[(KEPT.begin * DRAWS).floor], gaps[(KEPT.end * DRAWS).ceil - 1]]
    end

    # The members already in that had risen about as much as each new member in the year before, over its year after.
    def alike
      @alike ||= counted.filter_map { alike_of(it) }.then do |found|
        if found.any?
          Line.new(count: found.size, rose: mean(found.map(&:rose)), middle: Median.of(found.map(&:middle)),
                   ahead: mean(found.map(&:ahead)))
        end
      end
    end

    # How much of the new members' gap to the members already in those that had risen as much share: nil with no gap.
    # The rules were fixed before the figures were seen (ADR 0065).
    def alike_explains
      horizon = horizon_of(ANSWER)
      self.class.explains(*[horizon.line, alike, horizon.earlier].map { (it.ahead * 100).round })
    end

    # Whether chance could account for what is left between the new members and those that had risen as much.
    def alike_chance = gap_range(against: :alike)&.then { self.class.chance(*it.map(&:round)) }

    # In whole points, as shown.
    def self.explains(new, alike, earlier)
      return if new >= earlier

      if alike <= new then :all
      elsif alike >= earlier then :none
      else :part
      end
    end

    # A range in whole points, as shown: holding 0, ending on it, or lying to one side.
    def self.chance(low, high)
      return :edge if low.zero? || high.zero?

      low.negative? && high.positive? ? :within : :beyond
    end

    def best(key = ANSWER) = counted.select { it.after[key] }.max_by { it.after[key].lead }

    def news(since: nil)
      moves = counted.select { since.nil? || it.start.year >= since }.filter_map(&:news)
      return if moves.empty?

      News.new(count: moves.size, mean: mean(moves.map(&:stock)), middle: Median.of(moves.map(&:stock)),
               index: mean(moves.map(&:index)))
    end

    def recent_news = news(since: NEWS_SINCE)

    def chart
      return @chart if defined?(@chart)

      lines = counted.map(&:chart).reject(&:empty?)
      @chart = (Charts::JoinGaps.new(lines) if lines.any?)
    end

    # The newest year with a company counted, and how many of its own are ahead of the index so far.
    def latest_class
      @latest_class ||= counted.group_by { it.change.date.year }.max_by(&:first)&.then do |year, found|
        moving = found.select(&:so_far)
        LatestClass.new(year: year, count: moving.size, ahead: moving.count { it.so_far.ahead? },
                        best: moving.max_by { it.so_far.lead }, worst: moving.min_by { it.so_far.lead })
      end
    end

    LatestClass = Data.define(:year, :count, :ahead, :best, :worst)

    # [[year, additions newest first]], newest year first.
    def years = additions.group_by { it.change.date.year }.sort_by { -it.first }

    # The period shown in the list: a year, or the time since, for the newer ones.
    def year_after(found) = found.after[ANSWER] || found.so_far

    def coming = @coming ||= Sp500.coming(result.newest)

    def name_of(symbol) = names[symbol] || Sp500.name_of(symbol) || symbol
    def priced?(symbol) = names.key?(symbol)

    def so_far?(found) = !found.after[ANSWER]
    def addition_count = additions.size
    def change_count = Sp500::CHANGES.size
    def spin_off_count = Sp500::CHANGES.count { it.added_as == "spin_off" && it.date <= result.newest }

    private

    # For each day new members joined: [how many beat the index, the sum of the members' shares ahead, how many new
    # members].
    def clusters(key, against)
      counted.select { it.after[key] }.group_by(&:start).values.filter_map do |group|
        pairs = group.filter_map { |found| pair(found, key, against) }
        [pairs.sum(&:first), pairs.sum(&:last), pairs.size] if pairs.any?
      end
    end

    def pair(found, key, against)
      move = found.after[key]
      members = against == :alike ? alike_of(found) : earlier_of(move)
      [move.ahead? ? 1 : 0, members.ahead] if members
    end

    def alike_of(found) = result.alike[[found.symbol, found.start]]

    def gap(days) = (days.sum(&:first) - days.sum(&:second)) * 100.0 / days.sum(&:third)

    def horizon(key, moves)
      earlier = moves.filter_map { earlier_of(it) }
      Horizon.new(key: key, moves: moves, line: line_of(moves), index: moves.sum(&:index) / moves.size,
                  earlier: earlier_line(earlier), days: moves.map(&:from).uniq.size)
    end

    def earlier_line(found)
      Line.new(count: (found.sum(&:count).to_f / found.size).round, rose: mean(found.map(&:rose)),
               middle: Median.of(found.map(&:middle)), ahead: mean(found.map(&:ahead)))
    end

    def line_of(moves)
      Line.new(count: moves.size, rose: moves.count { it.stock > 1 }.to_f / moves.size,
               middle: Median.of(moves.map(&:stock)), ahead: moves.count(&:ahead?).to_f / moves.size)
    end

    def earlier_of(move) = result.earlier[[move.from, move.to]]
    def mean(values) = values.sum / values.size

    def names
      @names ||= Asset.where(symbol: [*additions.map(&:symbol), *additions.filter_map { it.change.left },
                                      *coming.flat_map { [it.joined, it.left] }].compact.uniq)
                      .to_h { [it.symbol, it.processed_name] }
    end
  end
end
