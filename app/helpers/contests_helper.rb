# frozen_string_literal: true

module ContestsHelper
  PARIS = ActiveSupport::TimeZone["Europe/Paris"]

  def contest_first_day(day) = l(day, format: :contest_day)

  def contest_first_day_options(page)
    options_for_select(page.first_days.map { [contest_first_day(it), it.iso8601] }, page.chosen_first_day&.iso8601)
  end

  # When the picks close, in New York's time and, on a French page, in Paris's: the two clocks change on other days.
  def contest_lock_time(contest)
    opens_at = contest.locks_at
    t("contests.lock_time", day: contest_first_day(contest.starts_on), new_york: l(opens_at, format: :contest_time),
                            paris: l(opens_at.in_time_zone(PARIS), format: :contest_time))
  end

  def contest_dates(contest)
    t("contests.dates", length: t("contests.lengths.#{contest.length}"), first: race_date(contest.starts_on),
                        last: race_date(contest.ends_on))
  end

  def contest_luck(page)
    key, values = page.luck
    return unless key

    t("contests.luck.#{key}", **values, length: t("contests.luck.lengths.#{values[:length]}"),
                                        share: contest_share(values[:share]))
  end

  # A share that rounds to 100% is not certain.
  def contest_share(share) = share >= 99.5 ? t("contests.luck.almost_all") : whole_percent(share)

  def contest_asset_name(asset) = asset ? "#{asset.processed_name} (#{asset.symbol})" : "?"

  def contest_holding_note(holding, page)
    return t("contests.ranking.paid") if holding.paid
    return unless holding.counted_on

    key = page.stopped?(holding) ? "stopped" : "late"
    t("contests.ranking.#{key}", date: race_date(holding.counted_on))
  end
end
