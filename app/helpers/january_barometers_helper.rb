# frozen_string_literal: true

module JanuaryBarometersHelper
  def january_latest_text(index)
    known, pending = index.signs.partition { |sign| index.latest.public_send(sign) }
    parts = known.map do |sign|
      t("january_barometers.latest.#{sign}.known", change: article_percent(index.latest.public_send(sign).change))
    end
    parts += pending.first(1).map { |sign| t("january_barometers.latest.#{sign}.pending") }
    t("january_barometers.latest.year", year: index.latest.year, signs: parts.join(", "))
  end

  def january_answer_text(index)
    shares = index.record(:january).to_h.transform_values { |summary| whole_percent(summary.rise_share) }
    t("january_barometers.answer", name: index.name, **shares)
  end
end
