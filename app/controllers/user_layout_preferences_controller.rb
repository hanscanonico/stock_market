# frozen_string_literal: true

class UserLayoutPreferencesController < ApplicationController
  before_action :authenticate_user!

  def reorder
    incoming = Array(params[:positions]).map(&:to_s) & UserLayoutPreference::DEFAULT_BLOCK_ORDER
    attempts = 0
    begin
      preference = current_user.layout_preference || current_user.build_layout_preference
      preference.block_order = incoming | preference.ordered_keys
      preference.save!
    rescue ActiveRecord::RecordNotUnique
      current_user.reload
      retry if (attempts += 1) < 2
      raise
    end
    head :ok
  end
end
