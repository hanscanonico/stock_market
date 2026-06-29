# frozen_string_literal: true

class UserLayoutPreferencesController < ApplicationController
  before_action :authenticate_user!

  # Persist a new block order for the current user. The layout is global (one row
  # per user), so this is not nested under an instrument. Unknown keys are
  # filtered out before saving, mirroring UserChartPreferencesController#reorder.
  def reorder
    keys = Array(params[:positions]).map(&:to_s)
                                    .select { |k| UserLayoutPreference::DEFAULT_BLOCK_ORDER.include?(k) }
    preference = current_user.layout_preference || current_user.build_layout_preference
    preference.block_order = keys
    preference.save!
    head :ok
  end
end
