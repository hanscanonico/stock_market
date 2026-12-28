# frozen_string_literal: true

module SavedScreenersHelper
  def saved_screener_condition(saved_screener)
    everything = saved_screener.category == "all"
    assets = everything ? t("saved_screeners.all_assets") : category_display_name(saved_screener.category)
    "#{alert_condition_summary(saved_screener)}\u00A0· #{assets}"
  end

  def saved_screener_last_run(saved_screener)
    if saved_screener.last_run_at
      t("saved_screeners.last_run", count: saved_screener.last_match_count.to_i,
                                    time: time_ago_in_words(saved_screener.last_run_at))
    else
      expected = saved_screener.active? && saved_screener.created_at.after?(1.day.ago)
      t("saved_screeners.never_run.#{expected ? 'expected' : 'waiting'}")
    end
  end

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
