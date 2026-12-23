# frozen_string_literal: true

module Arena
  # Every result behind a study's page, for anyone to check or use. Not ApplicationController, for the reason given
  # in ClaudePurchasesController.
  class StudyFilesController < ActionController::API
    RESULTS = { "stop-loss" => StopLossResult, "indicator-settings" => SettingResult }.freeze

    def show
      results = RESULTS.fetch(params[:study])
      return head :not_found if results.none?

      expires_in 1.hour, public: true
      send_data StudyExportService.call(results: results), type: :csv, filename: "#{params[:study]}-tests.csv"
    end
  end
end
