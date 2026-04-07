# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :default

  def perform
    AllAsset.order(:symbol).load

    Asset.asset_classes.each { |klass| klass.all.load }

    AssetValue.where(date: 30.days.ago..).load

    Rails.logger.info("[DatabasePrewarmJob] Pre-warm complete")
  end
end
