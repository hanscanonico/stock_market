# frozen_string_literal: true

module Admin
  class ConsentChoicesController < Admin::BaseController
    def index
      @page = Admin::ConsentChoices::IndexPage.build
    end
  end
end
