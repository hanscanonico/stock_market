# frozen_string_literal: true

class StreaksController < ApplicationController
  def index
    @page = Streaks::IndexPage.build
  end
end
