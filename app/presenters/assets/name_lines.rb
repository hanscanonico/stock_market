# frozen_string_literal: true

module Assets
  module NameLines
    # NVDA over NVIDIA Corporation, but LVMH over MC.PA: what people call it comes first.
    def name_lines(row)
      row.symbol.include?(".") ? { name: row.name, detail: row.symbol } : { name: row.symbol, detail: row.name }
    end
  end
end
