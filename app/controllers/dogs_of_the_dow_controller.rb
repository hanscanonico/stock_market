# frozen_string_literal: true

class DogsOfTheDowController < ApplicationController
  def index
    @page = DogsOfTheDow::IndexPage.build
  end
end
