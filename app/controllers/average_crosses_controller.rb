# frozen_string_literal: true

class AverageCrossesController < ApplicationController
  def index
    @page = AverageCrosses::IndexPage.build
  end
end
