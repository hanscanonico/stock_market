# frozen_string_literal: true

class SuperBowlsController < ApplicationController
  def index
    @page = SuperBowls::IndexPage.build
  end
end
