# frozen_string_literal: true

module MarketHolidaysHelper
  def market_holidays_title(page)
    return t("market_holidays.title_unknown") if page.years.empty?

    t("market_holidays.title", years: market_holidays_years(page.years))
  end

  def market_holidays_years(years) = years.map(&:to_s).to_sentence

  def market_holidays_seo(page)
    title = market_holidays_title(page)
    return { title: title, description: t("market_holidays.llms_txt.description") } unless page.around

    { title: page.years.any? ? t("market_holidays.seo.title", years: market_holidays_years(page.years)) : title,
      description: t("market_holidays.seo.description", year: page.first_year), share_card: "market_holidays" }
  end

  def market_holiday_name(day)
    t(day.short? ? "market_holidays.short_days.#{day.name}" : "market_holidays.names.#{day.name}")
  end

  def market_holiday_hours(day)
    return t("market_holidays.calendar.closed") unless day.short?

    local = day.closes_at.in_time_zone(MarketCalendar::ZONES.fetch(I18n.locale == :fr ? :paris : :new_york))
    t("market_holidays.calendar.short", clock: l(local, format: t("market_dates.hour_format")))
  end

  # The sessions before a closing day from the first year to the split and since, each beside any session then.
  def market_holidays_answer(page)
    early = page.early
    late = page.late
    t("market_holidays.around.answer", first_year: page.first_year, last_early: page.split_year - 1,
                                       split: page.split_year, early_rises: early.rises, early_total: early.total,
                                       early_share: whole_percent(early.rise_share),
                                       early_any: whole_percent(page.around.any[:early].rise_share),
                                       late_rises: late.rises, late_total: late.total,
                                       late_share: whole_percent(late.rise_share),
                                       late_any: whole_percent(page.late_any.rise_share))
  end

  def market_holidays_chance(page)
    chance = page.chance or return

    share = chance.share < 1 ? t("market_holidays.around.under_one") : whole_percent(chance.share)
    t("market_holidays.around.chance.#{chance.rare? ? :rare : :common}", split: page.split_year,
                                                                         count: page.late.total, share: share,
                                                                         times: (100 / chance.share).round)
  end

  def market_holidays_middle(page)
    t("market_holidays.around.middle", split: page.split_year, change: article_gap(page.late.change, precision: 2),
                                       any: article_gap(page.late_any.change, precision: 2))
  end

  def market_holidays_count(outcome)
    return "—" if outcome.total.zero?

    t("market_holidays.around.count", rises: outcome.rises, total: outcome.total)
  end

  def market_holidays_left_out(page)
    days = page.around.left_out.map do |holiday, date|
      t("market_holidays.reading.left_out_day", holiday: t("market_holidays.names.#{holiday}"), year: date.year)
    end
    t("market_holidays.reading.left_out", count: days.size, days: days.to_sentence) if days.any?
  end
end
