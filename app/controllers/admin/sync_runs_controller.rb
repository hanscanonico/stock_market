# frozen_string_literal: true

module Admin
  # Operator-facing freshness dashboard: which bulk syncs ran, whether they
  # finished, and which assets are failing or going stale.
  class SyncRunsController < Admin::BaseController
    def index
      @pagy, @runs = pagy(AssetSyncRun.recent, limit: 25)
      @page = Admin::SyncRuns::IndexPage.build
    end

    def show
      @run = AssetSyncRun.find(params[:id])
      @source_tallies = @run.attempts.tallies_by_price_source
      @pagy, @attempts = pagy(@run.attempts.recent, limit: 50)
    end
  end
end
