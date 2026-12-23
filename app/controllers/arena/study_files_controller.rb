# frozen_string_literal: true

module Arena
  # Every result behind a study's page, for anyone to check or use. Not ApplicationController, for the reason given
  # in ClaudePurchasesController.
  class StudyFilesController < ActionController::API
    RESULTS = { "stop-loss" => ExitLimitFile.new(kinds: %i[stop_loss trailing_stop]),
                "take-profit" => ExitLimitFile.new(kinds: %i[take_profit]),
                "indicator-settings" => SettingResult, "single-asset" => SingleAssetResults,
                "buy-and-hold" => StockResult }.freeze

    def show
      results = RESULTS.fetch(params[:study])
      rows = results.file_rows
      return head :not_found if rows.empty?

      expires_in 1.hour, public: true
      file = StudyExportService.call(rows: rows, columns: results.file_columns)
      send_data file, type: :csv, filename: "#{params[:study]}-tests.csv"
    end
  end
end
