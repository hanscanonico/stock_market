# frozen_string_literal: true

class UserLayoutPreferencesController < ApplicationController
  before_action :authenticate_user!

  # The client omits blocks hidden by Assets::ShowPage#block_visible?; merging into the saved order
  # keeps their relative position instead of re-appending them.
  def reorder
    incoming = Array(params[:positions]).map(&:to_s)
                                        .select { |k| UserLayoutPreference::DEFAULT_BLOCK_ORDER.include?(k) }
                                        .uniq
    attempts = 0
    begin
      preference = current_user.layout_preference || current_user.build_layout_preference
      preference.block_order = merge_order(preference.ordered_keys, incoming)
      preference.save!
    rescue ActiveRecord::RecordNotUnique
      current_user.reload
      retry if (attempts += 1) < 2
      raise
    end
    head :ok
  end

  private

  # `previous` is the full canonical order (every block key, exactly once), so
  # each incoming key fills exactly one slot, leaving hidden blocks where they were.
  def merge_order(previous, incoming)
    queue = incoming.dup
    previous.map { |key| incoming.include?(key) ? (queue.shift || key) : key }
  end
end
