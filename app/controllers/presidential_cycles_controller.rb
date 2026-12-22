# frozen_string_literal: true

class PresidentialCyclesController < ApplicationController
  def index
    @page = PresidentialCycles::IndexPage.build
  end
end
