# frozen_string_literal: true

module SuperBowlsHelper
  def super_bowl_current_text(year, last_date)
    t("super_bowls.current.#{year.rose? ? 'rise' : 'fall'}",
      year: year.year, team: year.team, conference: t("super_bowls.conferences.#{year.conference}"),
      call: t("super_bowls.calls.#{year.conference}"), date: l(last_date, format: :session),
      change: article_percent(year.change.abs, signed: false))
  end

  def super_bowl_verdict(year)
    return "—" unless year.full?

    t("super_bowls.verdicts.#{year.right? ? 'right' : 'wrong'}")
  end
end
