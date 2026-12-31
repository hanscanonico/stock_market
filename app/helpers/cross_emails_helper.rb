# frozen_string_literal: true

module CrossEmailsHelper
  def cross_email_form_id(symbols) = "cross-email-#{symbols.one? ? symbols.first.delete('^').downcase : 'any'}"

  def cross_email_lead(symbols, cross)
    return t("cross_emails.form.lead.any") unless symbols.one?

    t("cross_emails.form.lead.#{cross}", index: Asset.name_in_text(symbols.first))
  end

  # A reader finds the index of their own market first, as on the page of the crosses.
  def cross_email_index_options(symbols)
    names = Asset.where(symbol: symbols).index_by(&:symbol)
    home, others = symbols.partition { |symbol| symbol == "^FCHI" && I18n.locale == :fr }
    (home + others).filter_map { |symbol| [names[symbol].processed_name, symbol] if names[symbol] }
  end

  def cross_outcomes_line(kind, outcomes)
    figures = Articles::AverageCrossesService::HORIZONS.zip(outcomes).map do |sessions, outcome|
      note = cross_outcome_note(kind, outcome)
      "#{t("average_crosses.after.s#{sessions}")} #{article_percent(outcome.change)} (#{note})"
    end
    "#{t("average_crosses.after.#{kind}")}#{t('arena.colon')}#{figures.join(', ')}"
  end
end
