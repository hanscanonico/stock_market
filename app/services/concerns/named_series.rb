# frozen_string_literal: true

module NamedSeries
  private

  def series_from_rows(rows, names)
    names.index_with { |name| rows.map { |row| row&.fetch(name) } }
  end
end
