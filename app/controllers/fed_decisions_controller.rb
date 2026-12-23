# frozen_string_literal: true

class FedDecisionsController < ApplicationController
  def index
    @page = FedDecisions::IndexPage.build
  end
end
