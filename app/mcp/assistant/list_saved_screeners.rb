# frozen_string_literal: true

module Assistant
  class ListSavedScreeners < Tool
    tool_name "list_saved_screeners"
    title "Read the saved screeners"
    description "The user's saved screeners, which run once a day, with how many assets the last run found. " \
                "run_screener names the assets."
    takes
    annotations(**READS)

    def answer
      saved = user.saved_screeners.order(created_at: :desc).to_a
      { total: saved.size, limit: Entitlement.saved_screener_limit(user), page: address_of(:saved_screeners_path),
        saved_screeners: saved.map { |screener| SavedScreenerFacts.of(screener) } }.compact
    end
  end
end
