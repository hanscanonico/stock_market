# frozen_string_literal: true

# Loads the asset-block display order for the current request. Mirrors
# ChartPreferenceLoading: signed-in users get their saved order (reconciled with
# the canonical default), signed-out users get the default order.
module LayoutPreferenceLoading
  extend ActiveSupport::Concern

  private

  def build_block_order
    if current_user
      current_user.ordered_block_keys
    else
      UserLayoutPreference::DEFAULT_BLOCK_ORDER
    end
  end
end
