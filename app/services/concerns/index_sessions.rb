# frozen_string_literal: true

# Lookups in +sessions+, the ascending dates a service reads its index's closes on.
module IndexSessions
  private

  def session_before(day)
    place = (sessions.bsearch_index { it >= day } || sessions.size) - 1
    sessions[place] unless place.negative?
  end

  def session_on_or_before(day) = session_before(day + 1)
  def session_after(day) = sessions.bsearch { it > day }
end
