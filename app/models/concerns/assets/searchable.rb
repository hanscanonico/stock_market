# frozen_string_literal: true

module Assets
  module Searchable
    extend ActiveSupport::Concern

    APOSTROPHES = "'’"
    # TRANSLATE drops the characters that have no counterpart: the apostrophes.
    FOLDED_NAME = "TRANSLATE(LOWER(name), 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ''’', 'aaaaaaceeeeiiiinooooouuuuyy')"

    included do
      scope :search, lambda { |query|
        query = query.to_s.squish
        return all if query.empty?
        return none if fold_name(query).empty?

        # Share classes are quoted BRK.B and BRK-B depending on the source.
        symbol = sanitize_sql_like(query.downcase).tr("-", ".")
        name = sanitize_sql_like(fold_name(query))
        matches = where("REPLACE(LOWER(symbol), '-', '.') LIKE ? OR #{FOLDED_NAME} LIKE ?", "%#{symbol}%", "%#{name}%")
        translated = symbols_named(translated_names, query)
        matches = matches.or(where(symbol: translated + symbols_named(nicknames, query)))
        translated.empty? ? matches : matches.in_order_of(:symbol, translated, filter: false)
      }
    end

    class_methods do
      def fold_name(text)
        I18n.transliterate(text.delete(APOSTROPHES)).downcase
      end

      # Whole word starts only: "or" is gold in French, and also sits inside every "Corporation".
      def symbols_named(names, query)
        word_start = /\b#{Regexp.escape(fold_name(query))}/
        names.filter_map { |symbol, name| symbol if fold_name(name).match?(word_start) }
      end
    end
  end
end
