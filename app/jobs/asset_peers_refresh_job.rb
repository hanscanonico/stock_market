# frozen_string_literal: true

class AssetPeersRefreshJob < ApplicationJob
  queue_as :maintenance

  def perform
    count = Assets::PeersRefreshService.call
    Rails.logger.info("[AssetPeersRefreshJob] #{count} assets have others that move like them")
  end
end
