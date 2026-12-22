# frozen_string_literal: true

class ElectionsController < ApplicationController
  def index
    @page = Elections::IndexPage.build
  end
end
