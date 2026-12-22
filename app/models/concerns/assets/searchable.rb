# frozen_string_literal: true

module Assets
  module Searchable
    extend ActiveSupport::Concern

    APOSTROPHES = "'’"
    # TRANSLATE drops the characters that have no counterpart: the apostrophes.
    FOLDED_NAME = "TRANSLATE(LOWER(name), 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ''’', 'aaaaaaceeeeiiiinooooouuuuyy')"

    included do
      scope :search, lambda { |query|
        return all if query.blank?

        # Share classes are quoted BRK.B and BRK-B depending on the source.
        symbol = sanitize_sql_like(query.downcase).tr("-", ".")
        name = sanitize_sql_like(fold_name(query))
        matches = where("REPLACE(LOWER(symbol), '-', '.') LIKE ? OR #{FOLDED_NAME} LIKE ?", "%#{symbol}%", "%#{name}%")
        translated = symbols_translated_as(query)
        next matches if translated.empty?

        matches.or(where(symbol: translated)).in_order_of(:symbol, translated, filter: false)
      }

      scope :recently_synced, -> { order(last_synced_at: :desc) }
    end

    class_methods do
      def fold_name(text)
        I18n.transliterate(text.delete(APOSTROPHES)).downcase
      end

      # Whole word starts only: "or" is gold in French, and also sits inside every "Corporation".
      def symbols_translated_as(query)
        word_start = /\b#{Regexp.escape(fold_name(query))}/
        translated_names.filter_map { |symbol, name| symbol if fold_name(name).match?(word_start) }
      end
    end
  end
end
