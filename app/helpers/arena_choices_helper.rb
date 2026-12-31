# frozen_string_literal: true

module ArenaChoicesHelper
  def arena_choices_summary(choices)
    versions = choices.ready_versions
    losers = arena_counted("arena.claude.choices.losers", choices.losers_chosen,
                           offered: arena_count(choices.losers_offered))
    if versions.empty?
      return [t("arena.claude.choices.few", date: l(choices.since, format: :session),
                                            count: Arena::ShortlistChoices::ENOUGH_DECISIONS), losers].join(" ")
    end

    [arena_choices_verdict(versions), arena_choices_ranges(versions), arena_choices_too_new(choices), losers]
      .compact.join(" ")
  end

  def arena_choices_outcome_counts(choices)
    { paid_out: choices.paid_out, left_out: choices.left_out }.filter_map do |kind, count|
      arena_counted("arena.claude.choices.outcomes.#{kind}", count) if count.positive?
    end
  end

  # A share too small for a whole percent keeps a decimal, so a name chosen twice doesn't read as never.
  def arena_choice_share(value)
    return "—" if value.nil?

    arena_share(value, precision: arena_choice_precision(value))
  end

  def arena_short_model_name(id) = arena_model_name(id).delete_prefix("Claude ")

  private

  # Said only while more than half of every ready version's new choices come from the rising rules.
  def arena_choices_verdict(versions)
    t("arena.claude.choices.rising") if versions.all? { |version| version.rising_pct.to_f > 50 }
  end

  def arena_choices_ranges(versions)
    rising, falling = %i[rising_pct falling_pct].map { |share| arena_choice_range(versions.map(&share)) }
    arena_counted("arena.claude.choices.ranges", versions.size, model: arena_short_model_name(versions.first.model),
                                                                rising: rising, falling: falling)
  end

  def arena_choice_range(values)
    low, high = values.compact.minmax
    return arena_choice_share(high) if arena_choice_share(low) == arena_choice_share(high)

    t("arena.claude.choices.range", min: arena_choice_share(low), max: arena_choice_share(high),
                                    min_number: arena_decimal(low, arena_choice_precision(low)))
  end

  def arena_choice_precision(value) = value.positive? && value.round.zero? ? 1 : 0

  def arena_choices_too_new(choices)
    return if choices.too_new.empty?

    t("arena.claude.choices.too_new", count: choices.too_new.size,
                                      models: choices.too_new.map { |model| arena_short_model_name(model) }.to_sentence,
                                      date: l(choices.too_new_since, format: :session))
  end
end
