# frozen_string_literal: true

module RateDecisionsHelper
  # The Fed sets a range of rates, given by its top and its width. The ECB sets a single rate.
  def rate_decision_text(decision, range_width)
    return t("rate_decisions.unknown") if decision.kind.nil?

    rate = article_percent(decision.rate, signed: false, precision: 2)
    rate = "#{article_number(decision.rate - range_width)}–\u2060#{rate}" if range_width
    t("rate_decisions.decided.#{decision.kind}", rate: rate)
  end

  # Averages here are a few hundredths of a percent, which one decimal would hide.
  def rate_day_change(value, **) = article_percent(value&.round(2), precision: 2, **)
end
