# frozen_string_literal: true

module Assets
  module Searchable
    extend ActiveSupport::Concern

    included do
      scope :search, lambda { |query|
        return all if query.blank?

        sanitized_query = "%#{query.downcase}%"
        where(
          "LOWER(symbol) LIKE ? OR LOWER(name) LIKE ?",
          sanitized_query,
          sanitized_query
        )
      }

      scope :recently_synced, -> { order(last_synced_at: :desc) }
    end
  end
end
