# frozen_string_literal: true

module MarketStatistics
  # For each group, the chart of one of its pages and the extreme it shows. Nil without prices.
  class Pictures
    # A picture is narrow: a few columns fill it.
    WIDEST_ROOM = 25.0

    # The list does without a picture that fails.
    def self.of(group)
      new.public_send(group)
    rescue StandardError => e
      Sentry.capture_exception(e)
      nil
    end

    def rankings
      page = Sectors::IndexPage.build
      changes = page.rows.to_h { |row| [row.symbol, row.returns[page.period]] }.compact
      changes = changes.sort_by.with_index { |(_, change), place| [-change, place] }
      return if changes.empty?

      best, change = changes.first
      picture(:rankings, "/sp-500-sectors", Charts::Columns.new(changes.to_h { |symbol, value| [symbol, [value]] }),
              year: page.year, sector: Sectors::IndexPage.name_of(best), change: percent(change))
    end

    def returns
      return unless (index = HoldingPeriods::IndexPage.build.indexes.first)

      ranges = index.rows.to_h { |row| [row.years, [row.worst.yearly, row.best.yearly]] }
      years, *extremes = ranges.max.flatten
      worst, best = extremes.map { |change| percent(change) }
      picture(:returns, "/holding-periods", Charts::Ranges.new(ranges, widest_room: WIDEST_ROOM),
              name: index.name, held: I18n.t("holding_periods.years", count: years), worst: worst, best: best)
    end

    def calendar
      return unless (index = CalendarMonths::IndexPage.build.indexes.first)

      averages = index.months.transform_values { |row| [row.all_years.average] }
      best = index.best_month
      picture(:calendar, "/returns-by-month", Charts::Columns.new(averages),
              name: index.name, month: I18n.t("date.month_names")[best], change: percent(index.average(best)))
    end

    def events
      page = PresidentialCycles::IndexPage.build
      return unless page.last_date && (best = page.best(:all_terms))

      averages = page.lines.to_h { |line| [line.position, [line.all_terms.average]] }
      picture(:events, "/presidential-cycle", Charts::Columns.new(averages, widest_room: WIDEST_ROOM),
              position: I18n.t("presidential_cycles.ordinals.#{best.position}"),
              change: percent(best.all_terms.average))
    end

    def falls
      return unless (index = BearMarkets::IndexPage.build.indexes.first)

      chart = index.chart
      deepest = chart.deepest
      picture(:falls, "/bear-markets", chart.thinned,
              name: index.name, fall: percent(deepest.fall), year: deepest.date.year)
    end

    def records
      return unless (index = RecordHighs::IndexPage.build.indexes.first)

      year, most = index.most_records
      picture(:records, "/record-highs", index.chart, name: index.name, most: most, year: year)
    end

    private

    def picture(group, path, chart, **figures)
      title, caption = %w[title caption].map { |text| I18n.t("market_statistics.pictures.#{group}.#{text}", **figures) }
      Contents::Picture.new(path: LocalizedPath.for(path, I18n.locale), title: title, caption: caption, chart: chart)
    end

    def percent(value) = ApplicationController.helpers.article_percent(value)
  end
end
