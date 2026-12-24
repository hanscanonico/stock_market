# frozen_string_literal: true

# An alert on a symbol that is no longer quoted would wait forever.
module QuotedAssetAlert
  private

  def asset_still_quoted
    errors.add(:base, :no_longer_quoted, symbol: asset.symbol) if asset&.retired?
  end
end
