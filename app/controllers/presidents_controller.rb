# frozen_string_literal: true

class PresidentsController < ApplicationController
  def index
    @page = Presidents::IndexPage.build
  end
end
