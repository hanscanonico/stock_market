# frozen_string_literal: true

module SavedScreenersHelper
  def saved_screener_run_path(saved_screener)
    path_with_criteria(screeners_path, saved_screener_run_params(saved_screener))
  end

  def saved_screener_run_params(saved_screener)
    {
      saved_screener_id: saved_screener.id,
      indicator_kind: saved_screener.indicator_kind,
      period: saved_screener.period,
      output: saved_screener.output,
      comparator: saved_screener.comparator,
      threshold: saved_screener.threshold&.to_s("F"),
      compare_kind: saved_screener.compare_kind,
      compare_period: saved_screener.compare_period,
      compare_output: saved_screener.compare_output,
      category: saved_screener.category,
      params: saved_screener.params.presence
    }.compact
  end

  def saved_screener_prefill_fields(screener)
    criteria = screener.criteria
    fields = {
      category: screener.selected_category,
      indicator_kind: criteria.indicator_kind,
      period: criteria.period,
      output: criteria.output,
      comparator: criteria.comparator,
      threshold: criteria.threshold&.to_s("F"),
      compare_kind: criteria.compare_kind,
      compare_period: criteria.compare_period,
      compare_output: criteria.compare_output
    }.compact
    tags = fields.map { |key, value| hidden_field_tag("saved_screener[#{key}]", value, id: nil) }
    tags += criteria.params.map { |key, value| hidden_field_tag("saved_screener[params][#{key}]", value, id: nil) }
    safe_join(tags)
  end
end
