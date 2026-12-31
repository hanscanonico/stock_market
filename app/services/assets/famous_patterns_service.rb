# frozen_string_literal: true

module Assets
  # Each of FamousPatterns::ALL on an index, until the end of the year it was published and since.
  # A pattern without a day or a year on each side in both is left out.
  class FamousPatternsService
    include Callable
    include ArticleDataQueries

    FIRST_YEAR = FamousPatterns::FIRST_YEAR
    # The 200-day average of the first sessions needs the closes of the year before.
    FIRST_CLOSE = Date.new(FIRST_YEAR - 1, 1, 1)
    # +session+ is the index of the day's bar.
    Day = Data.define(:session, :date, :change)
    Result = Data.define(:last_date, :outcomes)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("famous_patterns", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @bars = closes_since_last_hole(asset, from: FIRST_CLOSE)
      return if @bars.empty?

      @days = @bars.each_cons(2).with_index(1).filter_map do |((_, before), (date, close)), session|
        Day.new(session: session, date: date, change: change_percent(before, close)) if date.year >= FIRST_YEAR
      end
      outcomes = FamousPatterns::ALL.filter_map { |pattern| outcome(pattern) }
      Result.new(last_date: @bars.last.first, outcomes: outcomes) if outcomes.any?
    end

    def outcome(pattern)
      before, since = [FIRST_YEAR..pattern.year, pattern.first_year_since..].map do |years|
        era(pattern.key, Date.new(years.begin)..(years.end && Date.new(years.end, 12, 31)))
      end
      FamousPatterns::Outcome.new(pattern: pattern, before: before, since: since) if before && since
    end

    def era(key, dates)
      case key
      when :mondays then weekday_era(1, dates)
      when :fridays then weekday_era(5, dates)
      when :month_turns then month_turns_era(dates)
      when :super_bowl then super_bowl_era(dates)
      when :january_barometer then january_barometer_era(dates)
      when :santa_claus then daily_era(dates) { rally_side(it) }
      when :holiday_eves then daily_era(dates) { holiday_side(it) }
      when :above_average then daily_era(dates) { average_side(it) }
      when :november_to_april then daily_era(dates) { winter_half?(it) }
      end
    end

    # The block tells whether a day is one of the pattern's, or nil while that can't be known yet.
    def daily_era(dates)
      known = days_in(dates).filter_map do |day|
        inside = yield(day)
        [inside, day.change] unless inside.nil?
      end
      split_era(known)
    end

    def weekday_era(weekday, dates)
      last_close_before, = @bars.take_while { |date, _| date < dates.begin }.last
      window = WeekdaysService.call(symbol: @symbol, from: last_close_before, to: dates.end)&.windows&.first
      return unless window

      day = window.weekdays.fetch(weekday)
      FamousPatterns::Era.new(pattern: day, others: window.all_days.without(day),
                              spread: spread(days_in(dates).map(&:change)))
    end

    def month_turns_era(dates)
      overall = MonthTurnsService.call(symbol: @symbol, from: dates.begin, to: dates.end)&.overall
      return unless overall

      turns, others = [overall.turns, overall.others].map do |sessions|
        ChangeSummary.new(total: sessions.count, rise_share: sessions.rise_share, average: sessions.average)
      end
      FamousPatterns::Era.new(pattern: turns, others: others, spread: spread(days_in(dates).map(&:change)))
    end

    # Koppett's own rule, which left the old NFL clubs that had moved to the AFC with the NFC.
    def super_bowl_era(dates)
      rows = Articles::CalendarReturnsService.call(symbol: @symbol)&.full_years || []
      changes = rows.to_h { [it.year, it.change] }
      years = SuperBowlWinners::ALL.select { |winner| changes[winner.year] && dates.cover?(Date.new(winner.year)) }
      split_era(years.map { |winner| [winner.first_conference == :nfc, changes[winner.year]] })
    end

    # A January that ended level is neither sign.
    def january_barometer_era(dates)
      years = JanuaryBarometerService.call(symbol: @symbol, since: FIRST_YEAR)&.years || []
      split_era(years.filter_map do |year|
        sign = year.january
        [sign.change.positive?, sign.rest] if sign&.rest && !sign.change.zero? && dates.cover?(Date.new(year.year))
      end)
    end

    def split_era(flagged)
      pattern, others = flagged.partition(&:first).map { |pairs| ChangeSummary.of(pairs.map(&:last)) }
      return if pattern.total.zero? || others.total.zero?

      FamousPatterns::Era.new(pattern: pattern, others: others, spread: spread(flagged.map(&:last)))
    end

    def days_in(dates) = (@days_in ||= {})[dates] ||= @days.select { |day| dates.cover?(day.date) }

    def spread(changes)
      mean = changes.sum / changes.size
      Math.sqrt(changes.sum { |change| (change - mean)**2 } / changes.size)
    end

    # The last sessions of December and the first of January. The newest December is unknown until it is over.
    def rally_side(day)
      return if day.date.month == 12 && day.date.year == @bars.last.first.year

      rally_sessions.include?(day.session)
    end

    def rally_sessions
      @rally_sessions ||= @bars.each_index.group_by { |session| @bars[session].first.beginning_of_month }
                               .flat_map { |month, sessions| rally_part(month, sessions) }.to_set
    end

    def rally_part(month, sessions)
      case month.month
      when 12 then sessions.last(SessionWindow::RALLY[:before])
      when 1 then sessions.first(SessionWindow::RALLY[:after])
      else []
      end
    end

    # Followed by a weekday without a session. Unknown for the newest one.
    def holiday_side(day)
      following, = @bars[day.session + 1]
      ((day.date + 1)...following).any?(&:on_weekday?) if following
    end

    def average_side(day)
      previous = day.session - 1
      average = averages[previous - AverageGaps::SLOW + 1] if previous >= AverageGaps::SLOW - 1
      @bars[previous].last > average if average
    end

    def averages = @averages ||= AverageGaps.averages(@bars.map(&:last), AverageGaps::SLOW)

    def winter_half?(day) = (CalendarMonthsService::HALVES[:november_to_april] - day.date.month) % 12 < 6
  end
end
