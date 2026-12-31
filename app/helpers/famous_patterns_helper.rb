# frozen_string_literal: true

module FamousPatternsHelper
  def famous_patterns_answer(page)
    verdicts = page.verdicts.select { |_, count| count.positive? }
    parts = verdicts.map { |verdict, count| t("famous_patterns.answer.verdicts.#{verdict}", count: count) }
    t("famous_patterns.answer.lead", total: page.outcomes.size, verdicts: parts.to_sentence)
  end

  def famous_patterns_strength_text(page)
    stronger = page.stronger
    return t("famous_patterns.answer.none_stronger") if stronger.empty?

    t("famous_patterns.answer.stronger", count: stronger.size, names: famous_pattern_names(stronger))
  end

  def famous_patterns_chance_text(page)
    beating = page.beating_chance
    key = if beating.empty? then :none
          elsif beating.size == page.outcomes.size then :all
          else :some
          end
    t("famous_patterns.answer.chance.#{key}", names: famous_pattern_names(beating))
  end

  def famous_patterns_studies_text
    studies = { mclean: "https://doi.org/10.1111/jofi.12365", marquering: "https://doi.org/10.1080/09603100500400361" }
    links = studies.to_h do |key, url|
      [key, link_to(t("famous_patterns.fading.#{key}"), url, target: "_blank", rel: "noopener")]
    end
    t("famous_patterns.fading.studies_html", **links)
  end

  def famous_pattern_name(outcome) = t("famous_patterns.patterns.#{outcome.key}.name")

  def famous_pattern_link(outcome)
    page = outcome.pattern.page
    page ? link_to(famous_pattern_name(outcome), famous_pattern_page_path(page)) : famous_pattern_name(outcome)
  end

  def famous_pattern_page_path(page) = public_send(:"#{page}_path")

  def famous_pattern_source(outcome)
    link_to(t("famous_patterns.patterns.#{outcome.key}.source"), outcome.pattern.source, target: "_blank",
                                                                                         rel: "noopener")
  end

  def famous_pattern_extra(outcome, era)
    article_percent(era.extra, precision: famous_pattern_precision(outcome), unit: false)
  end

  def famous_pattern_extra_class(outcome, era)
    article_change_class(era.extra, precision: famous_pattern_precision(outcome))
  end

  def famous_pattern_left(outcome)
    share = outcome.share_left
    return "—" unless share

    share.positive? ? whole_percent(share) : t("famous_patterns.none_left")
  end

  def famous_pattern_verdict(outcome) = outcome.verdict ? t("famous_patterns.verdicts.#{outcome.verdict}") : "—"
  def famous_pattern_chance(outcome) = t("famous_patterns.chance.#{outcome.beats_chance? ? 'yes' : 'no'}")

  def famous_pattern_lines(outcomes)
    lines = outcomes.select(&:verdict).map do |outcome|
      t("famous_patterns.line.#{outcome.verdict}", pattern: famous_pattern_name(outcome), year: outcome.year)
    end
    lines.join(" ")
  end

  private

  def famous_pattern_names(outcomes) = outcomes.map { t("famous_patterns.patterns.#{it.key}.in_text") }.to_sentence
  def famous_pattern_precision(outcome) = outcome.yearly ? 1 : 2
end
