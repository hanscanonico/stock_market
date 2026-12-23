# frozen_string_literal: true

module Arena
  # Every result behind a study's page, for anyone to check or use. Not ApplicationController, for the reason given
  # in ClaudePurchasesController.
  class StudyFilesController < ActionController::API
    RESULTS = { "stop-loss" => StopLossResult, "indicator-settings" => SettingResult,
                "single-asset" => SingleAssetResults }.freeze

    def show
      results = RESULTS.fetch(params[:study])
      rows = results.file_rows
      return head :not_found if rows.empty?

      expires_in 1.hour, public: true
      file = StudyExportService.call(rows: rows, columns: results::FILE_COLUMNS)
      send_data file, type: :csv, filename: "#{params[:study]}-tests.csv"
    end
  end
end
