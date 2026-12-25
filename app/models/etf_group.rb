# frozen_string_literal: true

# The US-listed funds of a type.
class EtfGroup < AssetGroup
  # Investors know funds by their symbols.
  def label(row) = "#{row.name} (#{row.symbol})"
end
