# frozen_string_literal: true

module ElectionsHelper
  def election_upcoming_text(upcoming, last_date)
    dates = { first: upcoming.election.first_round, second: upcoming.election.second_round,
              since: upcoming.since, last: last_date }.transform_values { |date| l(date, format: :session) }
    t("elections.upcoming", change: article_percent(upcoming.change), **dates)
  end
end
