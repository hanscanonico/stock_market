# frozen_string_literal: true

# Every event of the page with its dates, lists, source and figures. Not ApplicationController, for the reason given
# in Arena::ClaudePurchasesController.
class WarListFilesController < ActionController::API
  def show
    result = WarsAndAttacks::CasesService.call
    return head :not_found unless result

    expires_in 1.hour, public: true
    send_data WarsAndAttacks::FileService.call(result: result), type: :csv, filename: "wars-and-attacks.csv"
  end
end
