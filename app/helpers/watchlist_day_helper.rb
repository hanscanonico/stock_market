# frozen_string_literal: true

module WatchlistDayHelper
  def day_counts(day)
    counts = %i[rising falling unchanged].filter_map do |direction|
      count = day.public_send(direction)
      t("watchlist.day.#{direction}", count: count) if count.positive?
    end
    text = "#{counts.join(', ')}."
    day.several_days? ? t("watchlist.day.several_days", counts: text) : text
  end
end
