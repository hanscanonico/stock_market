# frozen_string_literal: true

class LargestEtfsController < ApplicationController
  def index
    @page = LargestEtfs::IndexPage.build(period: params[:period])
  end
end
