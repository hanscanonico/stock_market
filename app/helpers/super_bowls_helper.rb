# frozen_string_literal: true

module SuperBowlsHelper
  def super_bowl_current_text(year)
    t("super_bowls.current", year: year.year, team: year.team, call: t("super_bowls.calls.#{year.conference}"),
                             conference: t("super_bowls.conferences.#{year.conference}"))
  end

  def super_bowl_verdict(year)
    return "—" unless year.full?

    t("super_bowls.verdicts.#{year.right? ? 'right' : 'wrong'}")
  end
end
