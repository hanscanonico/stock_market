# frozen_string_literal: true

module Arena
  # What the ready-made strategies made, open to everyone.
  class ExamplesController < ApplicationController
    include QuoteRequests

    before_action :leave_for_the_stock, only: :show

    def index
      @page = Arena::ExamplesPage.build
    end

    def show
      @page = Arena::ExamplePage.build(slug: params.expect(:slug), asset: request.path_parameters[:asset],
                                       viewer: current_user)
      ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
    end

    private

    # The home page's links to a test on a stock, opened without its frame: these tests are listed on the stock's page.
    def leave_for_the_stock
      symbol = request.path_parameters[:asset]&.upcase
      return if symbol.nil? || Example::ASSETS.include?(symbol)

      tested = StockResult.recent.exists?(example_symbol: symbol, example_key: params.expect(:slug).underscore)
      redirect_to instrument_path(symbol, anchor: "asset-strategy-tests-title") if tested
    end
  end
end
