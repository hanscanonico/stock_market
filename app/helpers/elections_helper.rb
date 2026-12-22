# frozen_string_literal: true

module ElectionsHelper
  def election_upcoming_text(upcoming, last_date)
    dates = { second: upcoming.election.second_round, since: upcoming.since, last: last_date }
    t("elections.upcoming", change: article_percent(upcoming.change),
                            first: l(upcoming.election.first_round, format: t("elections.first_round_format")),
                            **dates.transform_values { |date| l(date, format: :session) })
  end
end
