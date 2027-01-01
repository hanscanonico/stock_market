# frozen_string_literal: true

class Sp500JoinsController < ApplicationController
  def index
    @page = Sp500Joins::IndexPage.build
  end
end
