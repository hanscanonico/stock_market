# frozen_string_literal: true

class ClockChangesController < ApplicationController
  def index
    @page = ClockChanges::IndexPage.build
  end
end
