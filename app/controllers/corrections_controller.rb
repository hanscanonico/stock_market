# frozen_string_literal: true

class CorrectionsController < ApplicationController
  def index
    @page = Corrections::IndexPage.build
  end
end
