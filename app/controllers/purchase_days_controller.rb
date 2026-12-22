# frozen_string_literal: true

class PurchaseDaysController < ApplicationController
  def index
    @page = PurchaseDays::IndexPage.build
  end
end
