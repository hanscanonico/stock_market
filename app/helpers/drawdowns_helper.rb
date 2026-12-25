# frozen_string_literal: true

module DrawdownsHelper
  def drawdown_count_text(page)
    t("drawdowns.count", name: page.name, year: page.first_date.year, count: page.falls.size)
  end

  def drawdown_under_way_text(page)
    return unless (fall = page.under_way)

    t("drawdowns.under_way", record: l(fall.peak_date, format: :session), low: l(fall.trough_date, format: :session),
                             depth: article_percent(-fall.depth, signed: false))
  end

  def drawdown_uncounted_text(page)
    return unless (fall = page.uncounted)

    t("drawdowns.uncounted", from: l(fall.peak_date, format: :session), back: l(fall.recovery_date, format: :session),
                             depth: article_percent(-fall.depth, signed: false))
  end

  def drawdown_recovery_text(page)
    quickest, slowest = page.recoveries.minmax
    return unless quickest

    t("drawdowns.recovery", count: page.recoveries.size, quickest: correction_duration(quickest),
                            slowest: correction_duration(slowest))
  end
end
