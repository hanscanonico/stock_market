# frozen_string_literal: true

class FamousPatternsController < ApplicationController
  def index
    @page = FamousPatterns::IndexPage.build
  end
end
