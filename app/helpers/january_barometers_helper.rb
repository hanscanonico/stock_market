# frozen_string_literal: true

module JanuaryBarometersHelper
  def january_latest_text(index)
    parts = index.known_signs.map do |sign|
      t("january_barometers.latest.#{sign}.known", change: article_percent(index.latest.public_send(sign).change))
    end
    parts << t("january_barometers.latest.#{index.pending_sign}.pending") if index.pending_sign
    t("january_barometers.latest.year", year: index.latest.year, signs: parts.join(", ")) if parts.any?
  end

  def january_answer_text(index)
    shares = index.record(:january).to_h.transform_values { |summary| whole_percent(summary.rise_share) }
    t("january_barometers.answer", name: index.name, **shares)
  end
end
