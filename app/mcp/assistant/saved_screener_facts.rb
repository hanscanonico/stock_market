# frozen_string_literal: true

module Assistant
  module SavedScreenerFacts
    def self.of(saved)
      run = { matches_found: saved.last_match_count, as_of: saved.last_run_at.iso8601 } if saved.last_run_at
      { name: saved.name, finds: ApplicationController.helpers.alert_condition_summary(saved), among: saved.category,
        status: saved.active? ? "active" : "paused", emails_new_matches: saved.notify?,
        saved_on: saved.created_at.to_date, **run.to_h }
    end
  end
end
