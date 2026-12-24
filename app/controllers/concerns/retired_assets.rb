# frozen_string_literal: true

module RetiredAssets
  private

  # The form couldn't offer the symbol; its page says why.
  def leave_retired_asset
    asset = Asset.find_by(id: params.permit(:asset_id)[:asset_id])
    return unless asset&.retired?

    refusal = PriceAlert.new.errors.generate_message(:base, :no_longer_quoted, symbol: asset.symbol)
    redirect_to instrument_path(asset), alert: refusal
  end
end
