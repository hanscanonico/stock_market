# frozen_string_literal: true

module Assets
  module NameLines
    # As Asset#common_name, for the rows of a ranking of stocks or of US funds.
    def name_lines(row)
      Asset.us_ticker?(row.symbol) ? { name: row.symbol, detail: row.name } : { name: row.name, detail: row.symbol }
    end
  end
end
