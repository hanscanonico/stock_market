# frozen_string_literal: true

class JanuaryBarometersController < ApplicationController
  def index
    @page = JanuaryBarometers::IndexPage.build
  end
end
