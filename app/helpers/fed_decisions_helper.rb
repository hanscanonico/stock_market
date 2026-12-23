# frozen_string_literal: true

module FedDecisionsHelper
  def fed_decision_text(decision)
    return t("fed_decisions.unknown") if decision.kind.nil?

    range = { lower: decision.lower, upper: decision.upper }.transform_values { |rate| article_number(rate) }
    t("fed_decisions.decided.#{decision.kind}", **range)
  end

  # Averages here are a few hundredths of a percent, which one decimal would hide.
  def fed_change(value, **) = article_percent(value&.round(2), precision: 2, **)
end
