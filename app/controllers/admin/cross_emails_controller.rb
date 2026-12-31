# frozen_string_literal: true

module Admin
  class CrossEmailsController < Admin::BaseController
    def index
      @page = Admin::CrossEmails::IndexPage.build
    end
  end
end
