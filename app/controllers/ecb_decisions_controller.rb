# frozen_string_literal: true

class EcbDecisionsController < ApplicationController
  def index
    @page = EcbDecisions::IndexPage.build
  end
end
