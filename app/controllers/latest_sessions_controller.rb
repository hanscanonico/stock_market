# frozen_string_literal: true

class LatestSessionsController < ApplicationController
  def index
    @page = LatestSessions::IndexPage.build
  end
end
