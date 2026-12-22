# frozen_string_literal: true

class RecordHighsController < ApplicationController
  def index
    @page = RecordHighs::IndexPage.build
  end
end
