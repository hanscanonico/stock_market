# frozen_string_literal: true

# The fall of an index from its high, on the pages of the falls of 10% and of 20%. +page+ is the block of their texts.
module FallsHelper
  def fall_state_text(page, standing)
    lowest = standing.lowest
    dates = { high: standing.peak.date, entered: standing.entered_on, low: lowest[:date], date: standing.date }
    t("#{page}.state.#{standing.state}_html", **dates.transform_values { |date| l(date, format: :session) },
                                              depth: article_percent(lowest[:depth]),
                                              turn: article_number(standing.turn_at))
  end

  def fall_alert(standing, asset)
    level_alert(asset, standing.turn_at, article_number(standing.turn_at)) unless standing.next_turn
  end
end
