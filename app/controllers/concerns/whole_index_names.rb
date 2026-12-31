# frozen_string_literal: true

# On the whole response rather than in a layout: frames and streams, which have none, replace headings too.
module WholeIndexNames
  extend ActiveSupport::Concern

  included do
    after_action :hold_index_names, if: -> { [Mime[:html], Mime[:turbo_stream]].include?(response.media_type) }
  end

  private

  def hold_index_names = response.body = IndexNames.hold(response.body)
end
