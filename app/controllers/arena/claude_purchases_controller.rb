# frozen_string_literal: true

module Arena
  # The purchases counted on the Claude page, for anyone to check or use. Not ApplicationController: Cloudflare gives
  # one copy to everyone, so it must hold neither the visitor's language nor their session.
  class ClaudePurchasesController < ActionController::API
    def index
      expires_in 1.hour, public: true
      send_data Arena::PurchaseExportService.call(round_ids: Arena::ClaudePage.build.round_ids),
                type: :csv, filename: "claude-purchases.csv"
    end
  end
end
