# frozen_string_literal: true

module ElectionsHelper
  def election_upcoming_text(election)
    t("elections.upcoming", first: l(election.first_round, format: t("elections.first_round_format")),
                            second: l(election.second_round, format: :session))
  end

  def election_so_far_text(upcoming, so_far)
    t("elections.so_far", since: l(upcoming.since, format: :session), **so_far_texts(so_far))
  end
end
