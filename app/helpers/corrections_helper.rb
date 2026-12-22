# frozen_string_literal: true

module CorrectionsHelper
  def correction_state_text(index)
    last = index.last
    state = if !last.over then "under_way"
            elsif index.below.zero? then "at_high"
            else "over"
            end
    dates = { high: last.high_on, entered: last.entered_on, low: last.low_on, date: index.last_date }
    t("corrections.state.#{state}_html", **dates.transform_values { |date| l(date, format: :session) },
                                         depth: article_percent(last.depth), below: article_percent(index.below))
  end

  def correction_count_text(index)
    t("corrections.count", year: index.first_date.year, count: index.corrections.size, finished: index.finished.size,
                           interval: correction_duration(index.days_between), reached: index.bear_markets.size)
  end

  def correction_recovery_text(index)
    shorter, longer = [index.shorter_falls, index.bear_markets].map { |falls| index.median_days(falls) }
    return if shorter.nil? || longer.nil?

    t("corrections.recovery", shorter: correction_duration(shorter), longer: correction_duration(longer))
  end

  def correction_year_after_text(index)
    return if index.years_after.empty?

    t("corrections.year_after", rises: index.years_after.count(&:positive?), total: index.years_after.size,
                                usual: article_percent(index.usual_rise_share, signed: false, precision: 0))
  end

  # In months up to two years, then in years.
  def correction_duration(days)
    months = (days / 30.4375).round
    return t("corrections.months", count: months) if months < 24

    years = (days / 365.25).round(1)
    t("corrections.years", years: article_number(years, precision: (years % 1).zero? ? 0 : 1))
  end
end
