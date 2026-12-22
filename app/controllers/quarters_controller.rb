# frozen_string_literal: true

class QuartersController < ApplicationController
  def index
    @page = Quarters::IndexPage.build
  end
end
