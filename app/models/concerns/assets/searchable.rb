# frozen_string_literal: true

module Assets
  module Searchable
    extend ActiveSupport::Concern

    included do
      scope :search, lambda { |query|
        return all if query.blank?

        pattern = "%#{sanitize_sql_like(query.downcase)}%"
        # Share classes are quoted BRK.B and BRK-B depending on the source.
        where("REPLACE(LOWER(symbol), '-', '.') LIKE ? OR LOWER(name) LIKE ?", pattern.tr("-", "."), pattern)
      }

      scope :recently_synced, -> { order(last_synced_at: :desc) }
    end
  end
end
