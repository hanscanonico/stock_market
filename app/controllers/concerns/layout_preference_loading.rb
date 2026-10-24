# frozen_string_literal: true

# Mirrors ChartPreferenceLoading for the asset-block order.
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
