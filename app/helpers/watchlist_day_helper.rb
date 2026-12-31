# frozen_string_literal: true

module WatchlistDayHelper
  def day_counts(day)
    counts = %i[rising falling unchanged].filter_map do |direction|
      count = day.public_send(direction)
      t("watchlist.day.#{direction}", count: count) if count.positive?
    end
    "#{counts.join(', ')}."
  end
end
